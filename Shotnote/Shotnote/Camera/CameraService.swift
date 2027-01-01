//
//  CameraService.swift
//  Shotnote
//
//  管相机：把摄像头、麦克风和"录成文件"连起来，负责开、关、录制。
//
//  AVFoundation 的相机像一根管道：
//  输入（后置摄像头、麦克风） → AVCaptureSession → 输出（录成 .mov 文件）
//  session 是中间的总开关：先把输入和输出接上（configure），再打开（start）。
//
//  Created by neyonought on 12/28/26.
//

// @preconcurrency：AVFoundation 比 Swift 的线程检查出现得早，有些类没有标"线程安全"，
// 编译器会一直警告。苹果文档说明 session 可以放在专门的后台线程里用，所以这里关掉这类警告。
@preconcurrency import AVFoundation

/// 配置相机时可能出的错用枚举列出来
enum CameraError: Error {
    case noCamera          // 找不到后置摄像头（比如在模拟器上）
    case noMicrophone      // 找不到麦克风
    case cannotAddInput    // 输入接不上 session
    case cannotAddOutput   // 输出接不上 session
}

/// nonisolated：这个项目默认所有代码都在主线程（界面线程）跑。
/// 相机的开关比较慢，要放到后台线程，所以这个类不绑定主线程。
///
/// NSObject, AVCaptureFileOutputRecordingDelegate：
///   录完一段视频后，系统要"回调"我们，告诉我们录好了没有。
///   接收回调的类要实现 AVCaptureFileOutputRecordingDelegate 这个接口（≈ Java 的 listener 接口），
///   苹果还规定这种类必须继承 NSObject（苹果所有老框架类的共同父类，≈ Java 的 Object）。
nonisolated class CameraService: NSObject, AVCaptureFileOutputRecordingDelegate {

    // MARK: - 常量

    /// 每段最长录多少秒。static let ≈ Java 的 static final
    static let maxClipSeconds: Double = 10

    // MARK: - 字段

    /// 相机的总开关。不是 private，因为第 3 步显示画面时要用它
    let session: AVCaptureSession = AVCaptureSession()

    /// 输出：把画面和声音录成视频文件
    private let movieOutput: AVCaptureMovieFileOutput = AVCaptureMovieFileOutput()

    /// 专门给相机用的后台线程。startRunning() 要等一两百毫秒，放在主线程会让界面卡一下。
    private let sessionQueue: DispatchQueue = DispatchQueue(label: "Shotnote.camera.session")

    /// 录完之后要通知谁。页面开始录之前把自己的处理方法放进来。
    /// 类型读法：一个函数，参数是 (视频文件路径, 是否成功)，没有返回值；可能为空（nil）。
    /// @MainActor：这个函数要在主线程执行，因为它会改界面上的文字。
    /// ≈ Java 里一个 listener 字段：private Listener onRecordingFinished = null;
    var onRecordingFinished: (@MainActor (URL, Bool) -> Void)? = nil

    // MARK: - 配置

    /// 把后置摄像头、麦克风、视频输出接到 session 上
    /// 只需要调用一次
    func configure() throws {
        // beginConfiguration / commitConfiguration 之间的改动会一次性生效，≈ 数据库事务
        self.session.beginConfiguration() // 开始改相机设置

        // defer：这个方法结束时一定会执行，不管是正常 return 还是中途 throw
        defer {
            self.session.commitConfiguration() // commit上去
        }

        // 0. 画质：.high 是这台手机能用的较高画质
        self.session.sessionPreset = .high

        // 1. 输入：后置广角摄像头（就是平时拍照默认那颗）
        // 三个参数：广角摄像头，拍摄视频的设备，后置摄像头。都没有的话就抛出错误
        let camera: AVCaptureDevice? = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        if camera == nil {
            throw CameraError.noCamera
        }
        // 告诉 session "以后用这个摄像头当画面来源"，相当于先把线插好
        let cameraInput: AVCaptureDeviceInput = try AVCaptureDeviceInput(device: camera!)
        if self.session.canAddInput(cameraInput) == false {
            throw CameraError.cannotAddInput
        }
        self.session.addInput(cameraInput)

        // 2. 输入：麦克风
        // 原理同上
        let microphone: AVCaptureDevice? = AVCaptureDevice.default(for: .audio)
        if microphone == nil {
            throw CameraError.noMicrophone
        }
        let microphoneInput: AVCaptureDeviceInput = try AVCaptureDeviceInput(device: microphone!)
        if self.session.canAddInput(microphoneInput) == false {
            throw CameraError.cannotAddInput
        }
        self.session.addInput(microphoneInput)

        // 3. 输出：录成视频文件
        if self.session.canAddOutput(self.movieOutput) == false {
            throw CameraError.cannotAddOutput
        }
        self.session.addOutput(self.movieOutput)

        // 4. 最长录 10 秒：到时间系统会自动停，不用我们自己写计时器去停
        // CMTime 是苹果表示时间的类型：seconds 秒，preferredTimescale 是精度（600 是视频常用值，不用管）
        self.movieOutput.maxRecordedDuration = CMTime(seconds: CameraService.maxClipSeconds, preferredTimescale: 600)
    }

    // MARK: - 开关

    /// 打开相机。打开后手机右上角会出现绿色小圆点，表示相机正在使用
    func start() {
        // self.sessionQueue.async {
        //  self.session.startRunning()
        // }
        // capture of 'self' with non-Sendable type 'CameraService' in a '@Sendable' closure
        // 改成下面的线程安全：
        // 主线程：继续管界面，随时响应你的点击
        // sessionQueue（相机线程）：去开相机、关相机这种慢活
        
        // 先把 session 取到一个局部变量里，后台线程只碰 session，不碰整个 self
        let session: AVCaptureSession = self.session

        // async { }：把这段代码交给后台线程去跑，这里不等它，马上返回
        self.sessionQueue.async {
            session.startRunning()
        }
    }

    /// 关闭相机（离开拍摄页时调用，省电）
    func stop() {
        let session: AVCaptureSession = self.session
        self.sessionQueue.async {
            session.stopRunning()
        }
    }

    // MARK: - 录制

    /// 现在是不是正在录
    func isRecording() -> Bool {
        return self.movieOutput.isRecording
    }

    /// 开始录，视频写到 fileURL 这个文件。
    /// 录完（手动停、到 10 秒自动停、或出错）后，系统会调用下面的 fileOutput(...) 方法。
    func startRecording(fileURL: URL) {
        // recordingDelegate: self 的意思是"录完了通知我（这个 CameraService）"
        self.movieOutput.startRecording(to: fileURL, recordingDelegate: self)
    }

    /// 手动停止录制。停下后同样会调用 fileOutput(...)
    func stopRecording() {
        self.movieOutput.stopRecording()
    }

    // MARK: - 录完的回调（AVCaptureFileOutputRecordingDelegate 接口要求的方法）

    /// 系统在录完时调用这个方法，不是我们自己调用的。≈ Java listener 里的 onFinished(...)
    /// 方法名和参数是苹果规定的，不能改。
    func fileOutput(_ output: AVCaptureFileOutput,
                    didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection],
                    error: Error?) {
        // 判断是否成功。
        // 坑：到 10 秒自动停时，系统也会传一个 error 进来（意思是"到最长时间了"），
        //     但视频其实是好的。所以要再看 error 里的一个标记，才知道到底成功没有。
        var success: Bool = true
        if error != nil {
            // as NSError：转成苹果老框架的错误类型，才能读到里面的详细信息（userInfo，一个字典）
            let nsError: NSError = error! as NSError

            // as? Bool：尝试转成 Bool，转不了就得到 nil（和 as! 不同，不会崩溃）
            let finishedSuccessfully: Bool? = nsError.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool
            if finishedSuccessfully != true {
                success = false
            }
        }

        // 通知页面。这个方法是在后台线程被调用的，而页面要在主线程改，
        // 所以用 Task { @MainActor in ... } 切回主线程再执行
        if self.onRecordingFinished != nil {
            let callback: @MainActor (URL, Bool) -> Void = self.onRecordingFinished!

            // success 是 var（可以改的变量），不能直接交给另一个线程。
            // 先复制到一个 let 里再交过去，和 start() 里先 let session 是同一个道理
            let finalSuccess: Bool = success

            Task { @MainActor in
                callback(outputFileURL, finalSuccess)
            }
        }
    }

    // MARK: - 工具

    /// 读出一个视频文件有多少秒。
    /// 读视频信息要花一点时间，所以是 async，调用时写 await
    static func loadDuration(fileURL: URL) async throws -> Double {
        let asset: AVURLAsset = AVURLAsset(url: fileURL)          // 把文件当成一个"视频素材"打开
        let duration: CMTime = try await asset.load(.duration)    // 读出时长
        return duration.seconds                                   // CMTime 转成秒
    }
}

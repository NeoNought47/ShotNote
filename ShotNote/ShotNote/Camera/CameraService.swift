//
//  CameraService.swift
//  ShotNote
//
//  管相机：把摄像头、麦克风和录成文件连起来。负责开、关、录制、切换前后摄像头。
//
//  AVFoundation 的相机像一根管道：
//  输入（摄像头、麦克风） → AVCaptureSession → 输出（录成 .mov 文件）
//  session 是中间的总开关：先把输入和输出接上（configure），再打开（start）。
//
//  Created by neyonought on 12/28/26.
//

// @preconcurrency：AVFoundation 比 Swift 的线程检查出现得早，有些类没有标"线程安全"，
// 编译器会一直警告。苹果文档说明 session 可以放在专门的后台线程里用，所以这里关掉这类警告。
@preconcurrency import AVFoundation

/// 配置相机时可能出的错用枚举列出来
enum CameraError: Error {
    case noCamera          // 找不到摄像头（比如在模拟器上）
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
///
///   AVCaptureFileOutputRecordingDelegate 是苹果定的一个协议，规定"谁想收到录完的通知，谁就要写一个叫 fileOutput(...) 的方法，参数必须是这几个"。
nonisolated class CameraService: NSObject, AVCaptureFileOutputRecordingDelegate {

    // MARK: - 常量

    /// 每段最长录多少秒。static let ≈ Java 的 static final
    static let maxClipSeconds: Double = 10

    // MARK: - 字段

    /// session - 相机的总开关。不是 private，因为第 3 步显示画面时要用它
    let session: AVCaptureSession = AVCaptureSession()

    /// 输出：把画面和声音录成视频文件
    private let movieOutput: AVCaptureMovieFileOutput = AVCaptureMovieFileOutput()

    /// 现在接在 session 上的摄像头输入。切换摄像头时要把它拔掉，所以得记住它。
    /// configure() 之前还没有，所以是可选类型，先是 nil
    private var cameraInput: AVCaptureDeviceInput? = nil

    /// 现在用的是前置还是后置。.back 后置，.front 前置
    private var cameraPosition: AVCaptureDevice.Position = .back

    /// 专门给相机用的后台线程。startRunning() 要等一两百毫秒，放在主线程会让界面卡一下。
    private let sessionQueue: DispatchQueue = DispatchQueue(label: "ShotNote.camera.session")

    /// 录完之后要通知谁。页面开始录之前把自己的处理方法放进来。
    /// 类型读法：一个函数，参数是 (视频文件路径, 是否成功)，没有返回值；可能为空（nil）。
    var onRecordingFinished: (@MainActor (URL, Bool) -> Void)? = nil

    // MARK: - 配置

    /// 把后置摄像头、麦克风、视频输出接到 session 上
    /// 只需要调用一次
    func configure() throws {
        // beginConfiguration / commitConfiguration 之间的改动会一次性生效，≈ 数据库事务
        self.session.beginConfiguration() // 开始改相机设置（我要开始改一堆东西了，你先别急着生效）

        // 在这begin和commit之间，各种 addInput、addOutput、设参数
        
        // defer：这个方法结束时一定会执行，不管是正常 return 还是中途 throw
        defer {
            self.session.commitConfiguration() // commit上去（改完了，现在一次性全部生效）
        }

        // 0. 画质：.high 是这台手机能用的较高画质
        self.session.sessionPreset = .high

        // 1. 输入：后置广角摄像头
        // 三个参数：1. 广角摄像头，2. 拍摄视频的设备，3. 后置摄像头。都没有的话就抛出错误
        let camera: AVCaptureDevice? = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        if camera == nil {
            throw CameraError.noCamera
        }
        // session插线：告诉 session "以后用这个摄像头当画面来源"，相当于先把线插好
        let cameraInput: AVCaptureDeviceInput = try AVCaptureDeviceInput(device: camera!)
        if self.session.canAddInput(cameraInput) == false {
            throw CameraError.cannotAddInput
        }
        self.session.addInput(cameraInput)
        self.cameraInput = cameraInput   // 记住它，切换摄像头时要拔掉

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

        // 3. session接上视频：输出：录成视频文件
        if self.session.canAddOutput(self.movieOutput) == false {
            throw CameraError.cannotAddOutput
        }
        self.session.addOutput(self.movieOutput)

        // 4. 最长录 10 秒：到时间系统会自动停，不用我们自己写计时器去停
        // CMTime 是苹果表示时间的类型：seconds 秒，preferredTimescale 是精度（600 是视频常用值，不用管）
        self.movieOutput.maxRecordedDuration = CMTime(seconds: CameraService.maxClipSeconds, preferredTimescale: 600)
    }

    // MARK: - 开关

    /// 打开相机 - 打开后手机右上角会出现绿色小圆点，表示相机正在使用
    func start() {
        // self.sessionQueue.async { self.session.startRunning() }
        // capture of 'self' with non-Sendable type 'CameraService' in a '@Sendable' closure
        // 改成下面的线程安全：
        // 主线程：继续管界面，随时响应你的点击
        // 非主线程：sessionQueue（相机线程）：去开相机、关相机这种慢活
        
        // 先把 session 取到一个局部变量里，后台线程只碰 session，不碰整个 self
        let session: AVCaptureSession = self.session

        // async { }：把这段代码交给后台线程去跑，这里不等它，马上返回（开相机 慢）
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

    // MARK: - 切换摄像头

    /// 前置后置互换。只换摄像头这一根线，麦克风和输出都不动。
    /// 正在录的时候不切（直接 return），页面上也应该把切换按钮藏起来。
    func switchCamera() throws {
        if self.movieOutput.isRecording {
            return
        }

        // 1. 算出要切到哪边：现在是后置就切前置，反过来也一样
        var newPosition: AVCaptureDevice.Position = .back
        if self.cameraPosition == .back {
            newPosition = .front
        }

        // 2. 找到那边的摄像头，包成 input（和 configure() 里一样）
        let newCamera: AVCaptureDevice? = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: newPosition)
        if newCamera == nil {
            throw CameraError.noCamera
        }
        let newInput: AVCaptureDeviceInput = try AVCaptureDeviceInput(device: newCamera!)

        // configure() 没成功过的话，就没有旧的可以拔
        if self.cameraInput == nil {
            throw CameraError.noCamera
        }
        let oldInput: AVCaptureDeviceInput = self.cameraInput!

        // 3. 在相机线程上拔旧的、插新的
        //    和 start() 一样先放进局部变量，后台线程不碰 self
        //    sync（同步）：和 start() 里的 async 不同，这里会等它做完再往下走，
        //    因为下面要根据"插没插上"来决定怎么更新字段。切换很快，等一下不会卡
        let session: AVCaptureSession = self.session
        let output: AVCaptureMovieFileOutput = self.movieOutput
        let switched: Bool = self.sessionQueue.sync { () -> Bool in
            // 拔和插放在一对 begin / commit 之间：中间"没有摄像头"的那一刻不会真的生效，画面不会闪黑
            session.beginConfiguration()
            defer {
                session.commitConfiguration()
            }

            session.removeInput(oldInput)
            if session.canAddInput(newInput) == false {
                session.addInput(oldInput)   // 新的接不上，把旧的插回去，相机至少还能用
                return false
            }
            session.addInput(newInput)
            CameraService.setMirroring(output: output, position: newPosition)
            return true
        }

        if switched == false {
            throw CameraError.cannotAddInput
        }

        // 4. 插上了，更新字段
        self.cameraInput = newInput
        self.cameraPosition = newPosition
    }

    /// 设置存下来的视频要不要左右翻转（Chloe 定的）：
    ///   前置：翻转，和预览一样像照镜子，用户看到什么就存什么
    ///   后置：不翻转
    /// 换了摄像头以后，输出的连接线会重建，所以每次切换后都要再设一次
    private static func setMirroring(output: AVCaptureMovieFileOutput, position: AVCaptureDevice.Position) {
        // connection(with: .video)：输出上负责画面的那根连接线，可能没有
        let connection: AVCaptureConnection? = output.connection(with: .video)
        if connection == nil {
            return
        }
        if connection!.isVideoMirroringSupported {
            connection!.automaticallyAdjustsVideoMirroring = false   // 不让系统自动决定，我们自己定
            connection!.isVideoMirrored = (position == .front)      // 前置为 true，后置为 false
        }
    }

    // MARK: - 录制

    /// 现在是否在录
    func isRecording() -> Bool {
        return self.movieOutput.isRecording
    }

    /// 开始录，视频写到 fileURL 这个文件。
    /// 录完（手动停/到 10 秒自动停/出错）后，系统会调用下面的 fileOutput(...)
    func startRecording(fileURL: URL) {
        // recordingDelegate: self 的意思是"录完了通知我（这个 CameraService）"
        self.movieOutput.startRecording(to: fileURL, recordingDelegate: self)
    }

    /// 手动停止录制，停下后同样会调用 fileOutput(...)
    func stopRecording() {
        self.movieOutput.stopRecording()
    }

    // MARK: - 录完的回调（AVCaptureFileOutputRecordingDelegate 接口要求的方法）

    /// 系统在录完时调用这个方法，不是我们自己调用的。整份代码里找不到一句 fileOutput(...)
    /// 方法名和参数是苹果规定的，不能改。
    func fileOutput(_ output: AVCaptureFileOutput,
                    didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection],
                    error: Error?) {
        // 判断是否录制成功
        // 到 10 秒自动停时，系统也会传一个 error 进来（意思是"到最长时间了"），
        // 但视频其实是好的。所以要再看 error 里的一个标记，才知道到底成功没有。
        var success: Bool = true
        if error != nil {
            // as NSError：转成苹果老框架的错误类型，才能读到里面的详细信息（userInfo，一个字典）
            let nsError: NSError = error! as NSError

            // 拿到的nsError.userInfo是一个字典，类型是any。as? Bool：尝试转成 Bool，转不了就得到 nil
            let finishedSuccessfully: Bool? = nsError.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool
            if finishedSuccessfully != true {
                success = false
            }
        }

        // 系统调用fileOutput(...)
        // 通知页面。这个方法是在后台线程被调用的，而页面要在主线程改
        if self.onRecordingFinished != nil {
            // 所以用 Task { @MainActor in ... } 切回主线程再执行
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

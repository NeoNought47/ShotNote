//
//  CameraService.swift
//  Shotnote
//
//  管相机：把摄像头、麦克风和"录成文件"连起来，负责开、关、录制。
//
//  AVFoundation 的相机像一根管道：
//      输入（后置摄像头、麦克风） → AVCaptureSession → 输出（录成 .mov 文件）
//  session 是中间的总开关：先把输入和输出接上（configure），再打开（start）。
//

// @preconcurrency：AVFoundation 比 Swift 的线程检查出现得早，有些类没有标"线程安全"，
// 编译器会一直警告。苹果文档说明 session 可以放在专门的后台线程里用，所以这里关掉这类警告。
@preconcurrency import AVFoundation

/// 配置相机时可能出的错
enum CameraError: Error {
    case noCamera          // 找不到后置摄像头（比如在模拟器上）
    case noMicrophone      // 找不到麦克风
    case cannotAddInput    // 输入接不上 session
    case cannotAddOutput   // 输出接不上 session
}

/// nonisolated：这个项目默认所有代码都在主线程（界面线程）跑。
/// 相机的开关比较慢，要放到后台线程，所以这个类不绑定主线程。
nonisolated class CameraService {

    // MARK: - 字段

    /// 相机的总开关。不是 private，因为第 3 步显示画面时要用它
    let session: AVCaptureSession = AVCaptureSession()

    /// 输出：把画面和声音录成视频文件
    private let movieOutput: AVCaptureMovieFileOutput = AVCaptureMovieFileOutput()

    /// 专门给相机用的后台线程。startRunning() 要等一两百毫秒，放在主线程会让界面卡一下。
    /// ≈ Java 里的一个单线程 ExecutorService
    private let sessionQueue: DispatchQueue = DispatchQueue(label: "Shotnote.camera.session")

    // MARK: - 配置

    /// 把后置摄像头、麦克风、视频输出接到 session 上。只需要调用一次。
    func configure() throws {
        // beginConfiguration / commitConfiguration 之间的改动会一次性生效，≈ 数据库事务
        self.session.beginConfiguration()

        // defer：这个方法结束时一定会执行，不管是正常 return 还是中途 throw。≈ Java 的 finally
        defer {
            self.session.commitConfiguration()
        }

        // 画质：.high 是这台手机能用的较高画质
        self.session.sessionPreset = .high

        // 1. 输入：后置广角摄像头（就是平时拍照默认那颗）
        let camera: AVCaptureDevice? = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        if camera == nil {
            throw CameraError.noCamera
        }
        let cameraInput: AVCaptureDeviceInput = try AVCaptureDeviceInput(device: camera!)
        if self.session.canAddInput(cameraInput) == false {
            throw CameraError.cannotAddInput
        }
        self.session.addInput(cameraInput)

        // 2. 输入：麦克风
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
    }

    // MARK: - 开关

    /// 打开相机。打开后手机右上角会出现绿色小圆点，表示相机正在使用
    func start() {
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
}

//
//  ContentView.swift
//  ShotNote
//
//  Created by neyonought on 12/19/26.
//
//  临时测试页面：先用来试相机功能，正式界面以后按 Chloe 的设计来做。
//

import SwiftUI

struct ContentView: View {

    // MARK: - 字段
    // @State：这个值一变，界面会自动刷新。≈ 一个改了就会通知界面重画的字段

    /// 屏幕底部显示的提示文字
    @State private var message: String = "正在打开相机…"

    /// 相机。用 @State 存着，界面刷新时不会重新 new 一个
    @State private var cameraService: CameraService = CameraService()

    /// 视频文件存在哪。要在 openCamera 里才能创建（创建可能失败），所以先是 nil
    @State private var videoStorage: VideoStorage? = nil

    /// 现在是不是正在录
    @State private var isRecording: Bool = false

    /// 倒计时：还剩几秒
    @State private var secondsLeft: Int = 10

    // MARK: - 界面

    var body: some View {
        // ZStack：后写的叠在先写的上面。这里是相机画面在底下，文字和按钮在上面
        ZStack {
            CameraPreviewView(session: self.cameraService.session)
                .ignoresSafeArea()   // 铺满整个屏幕，包括刘海和底部横条的区域

            VStack {
                // 右上角：切换前后摄像头。正在录的时候不显示
                HStack {
                    Spacer()   // 把按钮推到最右边
                    if self.isRecording == false {
                        Button {
                            self.switchCameraTapped()
                        } label: {
                            // systemName：苹果自带的图标（SF Symbols），不用自己准备图片
                            Image(systemName: "arrow.triangle.2.circlepath.camera")
                                .font(.system(size: 22))
                                .foregroundStyle(.white)
                                .frame(width: 48, height: 48)
                                .background(.black.opacity(0.5))
                                .clipShape(Circle())
                        }
                    }
                }
                .frame(height: 48)   // 按钮藏起来时也占着这块地方，下面的东西不会跳
                .padding(.horizontal, 20)

                // 录制时在顶部显示大号倒计时
                if self.isRecording {
                    Text("\(self.secondsLeft)")
                        .font(.system(size: 64, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.top, 40)
                }

                Spacer()   // 把下面的东西推到屏幕底部

                Text(self.message)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding()
                    .background(.black.opacity(0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                // 录制按钮：一个圆。没在录是白色，正在录是红色
                Button {
                    self.recordButtonTapped()
                } label: {
                    Circle()
                        .fill(self.isRecording ? Color.red : Color.white)   // 三目运算符，和 Java 一样
                        .frame(width: 72, height: 72)
                }
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
        }
        // .task：页面出现时自动执行一次，可以在里面 await
        .task {
            await self.openCamera()
        }
        // 页面消失时关相机
        .onDisappear {
            self.cameraService.stop()
        }
    }

    // MARK: - 打开相机

    /// 先要权限，再准备存储和相机，最后打开
    private func openCamera() async {
        let allowed: Bool = await CameraPermission.requestAll()
        if allowed == false {
            self.message = "有权限被拒绝了，要去 设置 → ShotNote 里打开"
            return
        }

        do {
            // 视频存到 Application Support/Videos
            let directory: URL = try VideoStorage.defaultDirectory()
            self.videoStorage = try VideoStorage(directory: directory)

            try self.cameraService.configure()
            self.cameraService.start()
            self.message = "相机打开了，点下面的圆开始录"
        } catch {
            // catch 里自动有一个叫 error 的变量，就是抛出来的那个错误
            self.message = "相机打开失败：\(error)"
        }
    }

    // MARK: - 切换摄像头

    /// 点右上角的切换按钮
    private func switchCameraTapped() {
        do {
            try self.cameraService.switchCamera()
        } catch {
            self.message = "切换摄像头失败：\(error)"
        }
    }

    // MARK: - 录制

    /// 点录制按钮：没在录就开始，正在录就停
    private func recordButtonTapped() {
        if self.isRecording {
            self.cameraService.stopRecording()
            return
        }

        if self.videoStorage == nil {
            self.message = "存储还没准备好"
            return
        }
        let storage: VideoStorage = self.videoStorage!

        // 1. 起一个新文件名，拼出完整路径
        let fileName: String = storage.makeNewFileName()
        let fileURL: URL = storage.fileURL(fileName: fileName)

        // 2. 告诉相机：录完了调用 recordingFinished
        //    这是一个闭包（≈ Java 的 lambda），录完时系统通过 CameraService 调用它
        self.cameraService.onRecordingFinished = { (url: URL, success: Bool) -> Void in
            self.recordingFinished(fileName: fileName, fileURL: url, success: success)
        }

        // 3. 开始录，开始倒计时
        self.cameraService.startRecording(fileURL: fileURL)
        self.isRecording = true
        self.secondsLeft = Int(CameraService.maxClipSeconds)
        self.message = "正在录…再点一下可以提前停"

        Task {
            await self.runCountdown()
        }
    }

    /// 每秒把倒计时减 1，直到停止录制或减到 0。
    /// 只是给人看的，真正 10 秒自动停是 CameraService 里的 maxRecordedDuration 做的
    private func runCountdown() async {
        while self.isRecording && self.secondsLeft > 0 {
            try? await Task.sleep(for: .seconds(1))   // 等 1 秒，不卡界面
            if self.isRecording {
                self.secondsLeft = self.secondsLeft - 1
            }
        }
    }

    /// 录完之后（不管是手动停还是到 10 秒自动停）被调用
    private func recordingFinished(fileName: String, fileURL: URL, success: Bool) {
        self.isRecording = false

        if success == false {
            self.message = "录制失败"
            return
        }

        // 读时长要 await，所以开一个 Task
        Task {
            do {
                let seconds: Double = try await CameraService.loadDuration(fileURL: fileURL)
                // String(format: "%.1f", x)：保留 1 位小数，和 Java 的 String.format 一样
                let secondsText: String = String(format: "%.1f", seconds)
                self.message = "已保存 \(fileName)\n时长 \(secondsText) 秒"
            } catch {
                self.message = "已保存，但读不出时长：\(error)"
            }
        }
    }
}

#Preview {
    ContentView()
}

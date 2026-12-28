//
//  CameraPermission.swift
//  Shotnote
//
//  请求相机和麦克风权限。
//  第一次调用时系统会弹窗问用户；用户选过之后再调用，不会再弹窗，直接返回之前的选择。
//  弹窗里显示的说明文字写在项目设置里（NSCameraUsageDescription、NSMicrophoneUsageDescription），
//  没写的话 App 一用相机就会崩溃。
//

import AVFoundation   // 苹果的音视频框架：相机、麦克风、录制、拼接、导出都在这里

class CameraPermission {

    /// 请求相机和麦克风权限，两个都允许才返回 true。
    ///
    /// async：这个方法要"等"用户在弹窗里点完才有结果，等的时候不会卡住界面。
    ///        调用时要写 await，≈ Java 里等一个 CompletableFuture 的结果。
    static func requestAll() async -> Bool {
        // .video 是相机，.audio 是麦克风。会依次弹两个窗
        let cameraAllowed: Bool = await AVCaptureDevice.requestAccess(for: .video)
        let microphoneAllowed: Bool = await AVCaptureDevice.requestAccess(for: .audio)

        return cameraAllowed && microphoneAllowed
    }
}

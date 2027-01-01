//
//  CameraPermission.swift
//  ShotNote
//
//  弹窗：请求相机和麦克风权限。
//  第一次调用时系统会弹窗问用户；用户选过之后再调用，不会再弹窗，直接返回之前的选择。
//  弹窗里显示的说明文字写在项目设置里（NSCameraUsageDescription、NSMicrophoneUsageDescription），
//
//  Created by neyonought on 12/28/26.
//

// AVFoundation：苹果的音视频框架：相机、麦克风、录制、拼接、导出都在这里
import AVFoundation

class CameraPermission {

    /// 请求相机&麦克风权限 两个都允许才返回 true。
    
    /// 异步 async：这个方法要等用户在弹窗里点完才有结果，等的时候不会卡住界面。
    /// 调用时要写 await
    static func requestAll() async -> Bool {
        let cameraAllowed: Bool = await AVCaptureDevice.requestAccess(for: .video) // 相机
        let microphoneAllowed: Bool = await AVCaptureDevice.requestAccess(for: .audio) // 麦克风

        return cameraAllowed && microphoneAllowed
    }
}

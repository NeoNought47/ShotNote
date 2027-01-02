//
//  CameraPreviewView.swift
//  ShotNote
//
//  把相机画面显示在 SwiftUI 页面上。
//
//  相机画面是老框架 UIKit 里的东西（AVCaptureVideoPreviewLayer），SwiftUI 不能直接用。
//  所以分两层：
//      PreviewUIView      UIKit 的 view，里面就是相机画面
//      CameraPreviewView  包一层，让 SwiftUI 能像用 Text、Button 一样用它
//  ≈ Java 里的适配器模式（Adapter）
//
//  Created by neyonought on 12/28/26.
//
//  CameraPreviewView。上次是从 UIKit 讲到 SwiftUI，这次换个角度，把它当成一个"工厂"来理解。
//  它是一个"造相机画面的工厂
//  SwiftUI 页面需要一块相机画面，但它自己不会造，于是找 CameraPreviewView："帮我造一个。" CameraPreviewView 造好交给它，就完事了。

import SwiftUI
@preconcurrency import AVFoundation

/// 老的UIKit 的 view：它的画面层（layer）直接换成相机画面层，真正显示相机画面
class PreviewUIView: UIView { // 造一个能显示相机画面的 view。
    /// 告诉 UIKit：这个 view 的画面层用 AVCaptureVideoPreviewLayer，而不是普通的层。
    /// 自己写一个 view，继承 UIView。等于 Java 的 class PreviewUIView extends UIView。
    /// override class var：重写父类的一个静态属性。
    override class var layerClass: AnyClass { // layerClass：决定这个 view 用什么 layer
        return AVCaptureVideoPreviewLayer.self // 让这个 view 一创建出来，身上的 layer 就是相机画面层，而不是普通的 layer。
    }

    /// 把画面层取出来，转成相机画面层的类型。
    /// as!：强制类型转换，≈ (AVCaptureVideoPreviewLayer) this.getLayer()。
    /// 上面已经保证了 layer 一定是这个类型
    func previewLayer() -> AVCaptureVideoPreviewLayer {
        return self.layer as! AVCaptureVideoPreviewLayer // 强制转换， return AVCaptureVideoPreviewLayer.self确保
    }
}

/// 现在有了一个能显示相机画面的 UIKit view，但 SwiftUI 页面还是用不了它。
///
/// 转换器，SwiftUI 能用的相机画面。用法：CameraPreviewView(session: cameraService.session)
///
/// UIViewRepresentable：苹果规定的"把 UIKit view 包给 SwiftUI 用"的接口，
/// 要实现 makeUIView 和 updateUIView 两个方法。≈ Java 里实现一个 interface
struct CameraPreviewView: UIViewRepresentable {

    /// 要显示哪个相机的画面session
    let session: AVCaptureSession

    /// 第一次显示时调用一次：创建 UIKit view，把 session 接上去
    func makeUIView(context: Context) -> PreviewUIView {
        let view: PreviewUIView = PreviewUIView() // 1. 造一个view
        view.previewLayer().session = self.session // 2. 插线

        // 画面铺满整个区域，多出来的部分裁掉（不留黑边）
        view.previewLayer().videoGravity = .resizeAspectFill
        return view
    }

    /// SwiftUI 刷新时调用。画面会自己更新，这里不用做什么，但接口要求必须写
    func updateUIView(_ uiView: PreviewUIView, context: Context) {
    }
}

//
//  CameraPreviewView.swift
//  Shotnote
//
//  把相机画面显示在 SwiftUI 页面上。
//
//  相机画面是老框架 UIKit 里的东西（AVCaptureVideoPreviewLayer），SwiftUI 不能直接用。
//  所以分两层：
//      PreviewUIView      UIKit 的 view，里面就是相机画面
//      CameraPreviewView  包一层，让 SwiftUI 能像用 Text、Button 一样用它
//  ≈ Java 里的适配器模式（Adapter）
//

import SwiftUI
@preconcurrency import AVFoundation

/// UIKit 的 view：它的画面层（layer）直接换成相机画面层
class PreviewUIView: UIView {

    /// 告诉 UIKit：这个 view 的画面层用 AVCaptureVideoPreviewLayer，而不是普通的层。
    /// override class var：重写父类的一个静态属性。≈ Java 里重写一个 static 方法
    override class var layerClass: AnyClass {
        return AVCaptureVideoPreviewLayer.self
    }

    /// 把画面层取出来，转成相机画面层的类型。
    /// as!：强制类型转换，≈ Java 的 (AVCaptureVideoPreviewLayer) this.getLayer()。
    ///      上面已经保证了 layer 一定是这个类型，所以这里可以放心用 !
    func previewLayer() -> AVCaptureVideoPreviewLayer {
        return self.layer as! AVCaptureVideoPreviewLayer
    }
}

/// SwiftUI 能用的相机画面。用法：CameraPreviewView(session: cameraService.session)
///
/// UIViewRepresentable：苹果规定的"把 UIKit view 包给 SwiftUI 用"的接口，
/// 要实现 makeUIView 和 updateUIView 两个方法。≈ Java 里实现一个 interface
struct CameraPreviewView: UIViewRepresentable {

    /// 要显示哪个相机的画面
    let session: AVCaptureSession

    /// 第一次显示时调用一次：创建 UIKit view，把 session 接上去
    func makeUIView(context: Context) -> PreviewUIView {
        let view: PreviewUIView = PreviewUIView()
        view.previewLayer().session = self.session

        // 画面铺满整个区域，多出来的部分裁掉（不留黑边）
        view.previewLayer().videoGravity = .resizeAspectFill
        return view
    }

    /// SwiftUI 刷新时调用。画面会自己更新，这里不用做什么，但接口要求必须写
    func updateUIView(_ uiView: PreviewUIView, context: Context) {
    }
}

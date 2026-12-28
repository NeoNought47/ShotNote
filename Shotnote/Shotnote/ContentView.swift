//
//  ContentView.swift
//  Shotnote
//
//  Created by neyonought on 12/19/26.
//
//  临时测试页面：先用来试相机功能，正式界面以后按 Chloe 的设计来做。
//

import SwiftUI

struct ContentView: View {

    /// 屏幕上显示的提示文字。
    /// @State：这个值一变，界面会自动刷新。≈ 一个改了就会通知界面重画的字段
    @State private var message: String = "正在打开相机…"

    /// 相机。用 @State 存着，界面刷新时不会重新 new 一个
    @State private var cameraService: CameraService = CameraService()

    var body: some View {
        // ZStack：后写的叠在先写的上面。这里是相机画面在底下，文字在上面
        ZStack {
            CameraPreviewView(session: self.cameraService.session)
                .ignoresSafeArea()   // 铺满整个屏幕，包括刘海和底部横条的区域

            VStack {
                Spacer()   // 把下面的文字推到屏幕底部
                Text(self.message)
                    .foregroundStyle(.white)
                    .padding()
                    .background(.black.opacity(0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.bottom, 40)
            }
        }
        // .task：页面出现时自动执行一次，可以在里面 await。
        // 这样不用点按钮，进来就开相机，也不会因为连点两次而重复配置
        .task {
            await self.openCamera()
        }
        // 页面消失时关相机
        .onDisappear {
            self.cameraService.stop()
        }
    }

    /// 先要权限，再配置相机，最后打开
    private func openCamera() async {
        let allowed: Bool = await CameraPermission.requestAll()
        if allowed == false {
            self.message = "有权限被拒绝了，要去 设置 → Shotnote 里打开"
            return
        }

        do {
            try self.cameraService.configure()
            self.cameraService.start()
            self.message = "相机打开了"
        } catch {
            // catch 里自动有一个叫 error 的变量，就是抛出来的那个错误
            self.message = "相机打开失败：\(error)"
        }
    }
}

#Preview {
    ContentView()
}

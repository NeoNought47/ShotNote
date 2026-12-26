//
//  VideoStorage.swift
//  Shotnote
//
//  管理手机上的视频文件（.mov）：起文件名、找到文件在哪、删除文件。
//  数据库里的 Clip 只存文件名，真正的视频文件由这里负责。
//

import Foundation

class VideoStorage {

    // MARK: - 字段

    /// 所有视频文件放在这个文件夹里。
    /// URL 在 Swift 里既可以表示网址，也可以表示手机上的文件路径，≈ Java 的 File / Path。
    private let directory: URL

    /// 苹果提供的文件工具：创建文件夹、判断文件在不在、删除文件。≈ Java 的 Files 工具类
    private let fileManager: FileManager = FileManager.default

    // MARK: - 构造函数

    /// 文件夹从外面传进来：App 里传 Application Support/Videos，测试里传一个临时文件夹。
    /// 和 Repository 接收 context 是同一个思路（依赖注入）。
    /// 文件夹不存在的话会自动创建。
    init(directory: URL) throws {
        self.directory = directory
        try self.fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// App 正式使用的文件夹：沙盒里的 Application Support/Videos。
    /// static ≈ Java 的 static 方法，不用创建对象就能调用：VideoStorage.defaultDirectory()
    static func defaultDirectory() throws -> URL {
        let appSupport: URL = try FileManager.default.url(
            for: .applicationSupportDirectory,   // 要 Application Support 这个文件夹
            in: .userDomainMask,                 // 在这个 App 自己的沙盒里
            appropriateFor: nil,
            create: true                         // 不存在就创建
        )
        return appSupport.appendingPathComponent("Videos")
    }

    // MARK: - 文件名和路径

    /// 给一条新视频起一个不会重复的文件名，比如 "3F2A9C1E-....mov"。
    /// 相机开始录制前调用，拍完后把这个名字存进 Clip.fileName。
    func makeNewFileName() -> String {
        return UUID().uuidString + ".mov"
    }

    /// 根据文件名，拼出这个视频在手机上的完整路径。
    /// 播放、导出时要用完整路径。
    func fileURL(fileName: String) -> URL {
        return self.directory.appendingPathComponent(fileName)
    }

    /// 这个视频文件现在存在吗。
    func fileExists(fileName: String) -> Bool {
        let path: String = self.fileURL(fileName: fileName).path
        return self.fileManager.fileExists(atPath: path)
    }

    // MARK: - 删除

    /// 删除视频文件。文件本来就不在的话什么也不做，不算出错。
    func deleteFile(fileName: String) throws {
        if self.fileExists(fileName: fileName) == false {
            return
        }
        try self.fileManager.removeItem(at: self.fileURL(fileName: fileName))
    }
}

//
//  Clip.swift
//  Shotnote
//
//  某个段落实际拍下来的一条短视频（10 秒以内）。
//  同一个段落可以拍好几条，导出时只能用其中一条。
//  对应 docs/data-model.md 里的 Clip 表。
//
//  Created by neyonought on 12/20/26.
//

import Foundation
import SwiftData

@Model
class Clip {

    // MARK: - 字段（对应表的列）

    /// 主键
    @Attribute(.unique) var id: UUID

    /// 属于哪个段落（一个段落能有多个视频，虽然最后只能选一个）。一对多关系的"多"这一头，另一头是 Shot.clips
    var shot: Shot?

    /// 视频文件名，比如 "3F2A...mov"。
    /// 只存文件名，不存完整路径：App 每次安装后沙盒路径可能会变，
    /// 用的时候再拼上文件夹路径。视频文件本身不进数据库。
    var fileName: String

    /// 原始视频时长，单位秒，比如 7.5
    var duration: Double

    /// 拍摄时间，用来找"最新拍的那条"
    var recordedAt: Date

    /// 裁剪起点（秒）。不改动原视频，只记下从哪里开始用
    var trimStart: Double

    /// 裁剪终点（秒）。默认等于 duration，也就是用到结尾
    var trimEnd: Double

    // MARK: - 构造函数

    /// 刚拍完时调用：不裁剪，从头用到尾。
    init(fileName: String, duration: Double) {
        self.id = UUID()
        self.fileName = fileName
        self.duration = duration
        self.recordedAt = Date()
        self.trimStart = 0
        self.trimEnd = duration
    }

    // MARK: - 方法

    /// 裁剪后实际会用到的时长（秒）。
    /// 比如原视频 10 秒，trimStart = 2，trimEnd = 8，结果是 6。
    func trimmedDuration() -> Double {
        return self.trimEnd - self.trimStart
    }
    
    /// 用来判断这条片段有没有被裁剪过
    func isTrimmed() -> Bool {
        return self.trimStart != 0 || self.trimEnd != self.duration
    }
}

//
//  ClipRepository.swift
//  Shotnote
//
//  片段（Clip）的增删改查：拍完后存进来、删除、选中用来导出的那条、裁剪。
//
//  Created by neyonought on 12/21/26.
//

import Foundation
import SwiftData

/// ClipRepository 可能抛出的错误。
enum ClipRepositoryError: Error {
    /// 裁剪范围不合法：起点要 >= 0，终点要 <= 视频时长，起点要小于终点
    case invalidTrimRange
}

class ClipRepository {

    // MARK: - 字段

    private let context: ModelContext

    /// 管手机上的视频文件。删除时要先删视频文件，再删数据库记录
    private let videoStorage: VideoStorage

    // MARK: - 构造函数

    /// videoStorage 也从外面传进来：App 里传正式文件夹，测试里传临时文件夹
    init(context: ModelContext, videoStorage: VideoStorage) {
        self.context = context
        self.videoStorage = videoStorage
    }

    // MARK: - 1. 查

    /// 取出某个段落的所有片段，按拍摄时间从早到晚排
    /// 提供一个Shot取出一个数组的Clip，按照时间比较两个片段的前后
    func fetchClips(shot: Shot) -> [Clip] {
        return shot.clips.sorted { (a: Clip, b: Clip) -> Bool in
            return a.recordedAt < b.recordedAt
        }
    }

    // MARK: - 2. 增

    /// 相机拍完一条后调用：把片段记录存进数据库，返回新建的片段。
    /// 视频文件本身由相机模块存好，这里只记文件名和时长。
    func addClip(shot: Shot, fileName: String, duration: Double) throws -> Clip {
        let clip: Clip = Clip(fileName: fileName, duration: duration)
        shot.clips.append(clip) /// 把提供的clip加到shot上面
        try self.context.save()
        return clip
    }

    // MARK: - 3. 选中（为导出）

    /// 把这条片段设为它所在段落 导出时用的那条
    func selectClip(clip: Clip) throws {
    /// if let shot = clip.shot {
        /// shot.selectedClipId = clip.id
    /// }
        if clip.shot != nil {
            let shot: Shot = clip.shot!
            shot.selectedClipId = clip.id
        }
        try self.context.save()
    }

    /// 取消段落的选中。之后导出时会用最新拍的那条（见 Shot.clipForExport）。
    func clearSelection(shot: Shot) throws {
        shot.selectedClipId = nil
        try self.context.save()
    }

    // MARK: - 4. 裁剪

    /// 设置裁剪范围（单位秒）。不改原视频，只记下起点和终点。
    /// 范围不合法时抛出 ClipRepositoryError.invalidTrimRange，片段保持不变。
    func trimClip(clip: Clip, start: Double, end: Double) throws {
        if start < 0 || end > clip.duration || start >= end {
            throw ClipRepositoryError.invalidTrimRange
        }
        clip.trimStart = start
        clip.trimEnd = end
        try self.context.save()
    }

    // MARK: - 5. 删

    /// 删除片段。如果删的正好是选中的那条，把段落的 selectedClipId 清空。
    ///
    /// 先删这条片段的视频文件，再删记录。
    func deleteClip(clip: Clip) throws {
        // 先删视频文件
        try self.videoStorage.deleteFile(fileName: clip.fileName)

        // 找到这条片段属于哪个段落
        if clip.shot != nil {
            let shot: Shot = clip.shot!

            // 如果删的正是选中的那条，清空选中
            if shot.selectedClipId == clip.id {
                shot.selectedClipId = nil
            }
        }
        self.context.delete(clip)
        try self.context.save()
    }
}

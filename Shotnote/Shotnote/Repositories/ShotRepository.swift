//
//  ShotRepository.swift
//  Shotnote
//
//  段落（Shot）的增删改查。除了存取，还负责维护 sortIndex：
//  序号始终是从 1 开始的连续数字 1、2、3……
//
//  Created by neyonought on 12/21/26.
//

import Foundation
import SwiftData

class ShotRepository {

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

    // MARK: - 函数
    // MARK: - 1. 查

    /// 取出某个计划的所有段落（返回的是段落数组），按 sortIndex 从小到大排好
    func fetchShots(plan: Plan) -> [Shot] {
        return plan.sortedShots()
    }

    // MARK: - 2. 增

    /// 在计划最后新增一个段落，返回新建的段落。
    /// 加上标题，可选note
    /// 序号 = 当前最大序号 + 1；计划里还没有段落时，序号是 1。
    func addShot(plan: Plan, title: String, note: String? = nil) throws -> Shot {
        var maxIndex: Int = 0
        for shot in plan.shots { // 选出最大index
            if shot.sortIndex > maxIndex {
                maxIndex = shot.sortIndex
            }
        }

        let newShot: Shot = Shot(sortIndex: maxIndex + 1, title: title, note: note)
        plan.shots.append(newShot)
        try self.context.save()
        return newShot
    }

    // MARK: - 3. 改

    /// 修改段落的标题和备注
    func updateShot(shot: Shot, title: String, note: String?) throws {
        shot.title = title
        shot.note = note
        try self.context.save()
    }

    // MARK: - 4. 删

    /// 删除段落，【排在它后面的段落序号都减 1】
    /// 比如 1、2、3、4 删掉 2，原来的 3、4 变成 2、3。
    ///
    /// 级联只删片段记录，所以先删掉这个段落所有片段的视频文件。
    func deleteShot(shot: Shot) throws {
        let deletedIndex: Int = shot.sortIndex

        // 先删这个段落所有片段的视频文件
        for clip in shot.clips {
            try self.videoStorage.deleteFile(fileName: clip.fileName)
        }

        // 先把后面的段落往前挪
        if shot.plan != nil {
            let plan: Plan = shot.plan!
            for other in plan.shots {
                if other.sortIndex > deletedIndex {
                    other.sortIndex -= 1
                }
            }
        }

        // 再删掉它（它的片段记录会被级联删除）
        self.context.delete(shot)
        try self.context.save()
    }

    // MARK: - 5. 排序

    /// 用户拖动调整顺序后调用：按 newOrder 数组的顺序，重新编号 1、2、3……
    /// newOrder 要包含这个计划的全部段落。
    func reorderShots(plan: Plan, newOrder: [Shot]) throws {
        var index: Int = 1
        for shot in newOrder {
            shot.sortIndex = index
            index += 1
        }
        try self.context.save()
    }
}

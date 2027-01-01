//
//  Shot.swift
//  ShotNote
//
//  拍摄清单里的一个段落，比如"第 1 段：Boston Common Frog Pond"。
//  对应 docs/data-model.md 里的 Shot 表。
//
//  Created by neyonought on 12/20/26.
//

import Foundation
import SwiftData

@Model
class Shot {

    // MARK: - 字段（对应表的列）

    /// 主键
    @Attribute(.unique) var id: UUID

    /// 属于哪个计划。
    /// 类型后面的 ? 表示optional 可以为nil，≈ Java 里可以是 null。
    /// 这是一对多关系的 多 这一头，另一头是 Plan.shots。一个Plan可以有多个Shots
    var plan: Plan?

    /// 在清单里的序号：1, 2, 3……
    var sortIndex: Int

    /// 段落标题，比如"Boston Common Frog Pond"
    var title: String

    /// 可选的（optional）拍摄备注，比如“从左往右慢慢摇”/“拍摄路人”。
    var note: String?

    /// 选中用来导出的那条片段的 id。没选的话是 nil
    /// 这里存 id 而不是对象引用，避免和下面的 clips 关系混在一起。
    var selectedClipId: UUID?

    /// 这个段落拍过的所有片段（一对多），一个段落可以有多个片段Clip
    /// - deleteRule: .cascade  删除段落时，自动删掉它的所有片段记录
    /// - inverse: \Clip.shot   另一头是 Clip 里的 shot 字段
    @Relationship(deleteRule: .cascade, inverse: \Clip.shot)
    var clips: [Clip]

    // MARK: - 构造函数

    /// note 后面的 = nil 是默认值：调用时不传 note 就是空。
    init(sortIndex: Int, title: String, note: String? = nil) {
        self.id = UUID()
        self.sortIndex = sortIndex
        self.title = title
        self.note = note
        self.selectedClipId = nil
        self.clips = []
    }

    // MARK: - 方法

    /// 导出时这个段落用哪条（只能选一个）片段。规则（见 data-model.md）：
    /// 规则 1. 有选中的片段，就用选中的
    /// 规则 2. 没选中，就用最新拍的那条
    /// 规则 3. 一条都没拍，返回 nil，导出时跳过这个段落
    func clipForExport() -> Clip? {
        // 规则 1：在 clips 里找 id 等于 selectedClipId 的那条
        if self.selectedClipId != nil {
            let selectedId: UUID = self.selectedClipId!
            for clip in self.clips {
                if clip.id == selectedId {
                    return clip
                }
            }
        }

        // 规则 2：找 recordedAt 最晚的那条
        var latest: Clip? = nil
        for clip in self.clips {
            if latest == nil || clip.recordedAt > latest!.recordedAt {
                latest = clip
            }
        }

        // 规则 3：clips 为空时，latest 还是 nil
        return latest
    }
}

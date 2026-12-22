//
//  Plan.swift
//  Shotnote
//
//  一次拍摄计划，比如"周末去Boston Common"。
//  对应 docs/data-model.md 里的 Plan 表。
//
//  Created by neyonought on 12/19/26.
//

import Foundation   // 提供 UUID、Date 这些基础类型，类似 java.util
import SwiftData    // 苹果的 ORM，类似 JPA

@Model              // ≈ JPA 的 @Entity：这个类的对象会被存进数据库
class Plan {

    // MARK: - 字段（对应表的列）

    /// 1. 主键。@Attribute(.unique) 保证不重复，≈ JPA 的 @Id
    @Attribute(.unique) var id: UUID

    /// 2. 计划名称
    var name: String

    /// 3. 创建时间，计划列表按它排序
    var createdAt: Date

    /// 这个计划的所有段落（一对多，一个计划能有多个段落）
    /// - deleteRule: .cascade  删除计划时，自动删掉它的所有段落
    /// - inverse: \Shot.plan   和 Shot 里的 plan 字段是同一条关系的两端
    @Relationship(deleteRule: .cascade, inverse: \Shot.plan)
    var shots: [Shot]

    // MARK: - 构造函数
    init(name: String) {
        self.id = UUID()
        self.name = name
        self.createdAt = Date()
        self.shots = []
    }

    // MARK: - 方法

    /// 返回按 sortIndex 从小到大排好序的段落。使用内置sorted
    func sortedShots() -> [Shot] {
        return self.shots.sorted { (a: Shot, b: Shot) -> Bool in
            return a.sortIndex < b.sortIndex
        }
    }

    /// 有几个段落能导出（也就是 clipForExport() 不是 nil 的段落数）。
    /// 导出页会显示"5 个段落中有 3 个已拍摄"。
    /// for 循环遍历 self.shots，每个 shot 调用 clipForExport()，不是 nil 就计数 +1
    func exportableShotCount() -> Int {
        var count: Int = 0
        for shot in self.shots {
            if shot.clipForExport() != nil {
                count += 1
            } else {
                continue
            }
        }
        return count
    }
}

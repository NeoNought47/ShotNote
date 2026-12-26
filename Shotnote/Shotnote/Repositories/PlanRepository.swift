//
//  PlanRepository.swift
//  Shotnote
//
//  计划（Plan）的增删改查。页面不直接碰数据库，统一调用这里的方法。
//  大概相当于 Java 里的 PlanDao / PlanRepository。
//
//  Created by neyonought on 12/21/26.
//

import Foundation
import SwiftData

class PlanRepository {

    // MARK: - 字段

    /// 数据库操作的入口，≈ JPA 的 EntityManager。
    /// private：只有这个类自己能用，页面拿不到，只能通过下面的方法操作数据。
    /// context 来自数据库，存、取、删都要通过 context
    private let context: ModelContext

    /// 管手机上的视频文件。删除时要先删视频文件，再删数据库记录
    private let videoStorage: VideoStorage

    // MARK: - 构造函数

    /// context 从外面传进来，而不是自己 new 一个：
    /// App 里传真正的数据库，测试里传内存数据库。≈ Java 的依赖注入。
    /// videoStorage 也从外面传进来：App 里传正式文件夹，测试里传临时文件夹
    init(context: ModelContext, videoStorage: VideoStorage) {
        self.context = context
        self.videoStorage = videoStorage
    }

    // MARK: - 1. 查 - 取出所有计划，最新建的排在最前面。

    /// throws：可能抛异常（比如数据库读失败）
    func fetchAllPlans() throws -> [Plan] {
        // FetchDescriptor ≈ SQL 的 SELECT * FROM Plan ORDER BY createdAt DESC
        let descriptor: FetchDescriptor<Plan> = FetchDescriptor<Plan>( // descriptor是一种FetchDescriptor<Plan>，全拿出来然后排序
            sortBy: [SortDescriptor(\Plan.createdAt, order: .reverse)]
        )
        return try self.context.fetch(descriptor)
    }

    // MARK: - 2. 增 - 新建一个计划并存进数据库，返回新建的计划。

    func createPlan(name: String) throws -> Plan {
        let plan: Plan = Plan(name: name)
        self.context.insert(plan)
        try self.context.save()      // 真正写进数据库
        return plan
    }

    // MARK: - 3. 改 - 修改计划名称。

    func renamePlan(plan: Plan, newName: String) throws {
        plan.name = newName
        try self.context.save()
    }

    // MARK: - 4. 删 - 删除计划。它的段落和片段记录会被级联删除（Plan.shots 上的 deleteRule: .cascade）。

    /// 级联只删数据库记录，不会删手机上的视频文件，所以先手动删掉所有片段的视频文件，再删记录。
    func deletePlan(plan: Plan) throws {
        // 先删视频文件：计划 → 每个段落 → 每条片段
        for shot in plan.shots {
            for clip in shot.clips {
                try self.videoStorage.deleteFile(fileName: clip.fileName)
            }
        }

        // 再删记录（段落和片段记录会被级联删除）
        self.context.delete(plan)
        try self.context.save()
    }
}

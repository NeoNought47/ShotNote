//
//  PlanRepositoryTests.swift
//  ShotListTests
//
//  PlanRepository 的单元测试。
//

import XCTest
import SwiftData
@testable import ShotList

@MainActor
final class PlanRepositoryTests: XCTestCase {

    /// 每个测试用一个全新的内存数据库
    private func makeContext() throws -> ModelContext {
        let config: ModelConfiguration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container: ModelContainer = try ModelContainer(
            for: Plan.self, Shot.self, Clip.self,
            configurations: config
        )
        return ModelContext(container)
    }

    func testCreatePlanThenFetchReturnsIt() throws {
        // ① 准备：建内存数据库和 repository
        let context: ModelContext = try self.makeContext()
        let repository: PlanRepository = PlanRepository(context: context)

        // ② 操作：新建一个叫 "Boston" 的计划
        let plan: Plan = try repository.createPlan(name: "Boston")
        
        // ③ 检查：fetchAllPlans() 应该返回 1 个计划，名字是 "Boston"
        let plans: [Plan] = try repository.fetchAllPlans()
        
        XCTAssertEqual(plans.count, 1)
        XCTAssertEqual(plans[0].name, "Boston")
    }

    func testFetchAllPlansPutsNewestFirst() throws {
        let context: ModelContext = try self.makeContext()
        let repository: PlanRepository = PlanRepository(context: context)

        let older: Plan = try repository.createPlan(name: "Older")
        older.createdAt = Date(timeIntervalSinceNow: -60)   // 假装是一分钟前建的
        let newer: Plan = try repository.createPlan(name: "Newer")

        let plans: [Plan] = try repository.fetchAllPlans()

        XCTAssertEqual(plans.count, 2)
        XCTAssertEqual(plans[0].id, newer.id)   // 新的在前
        XCTAssertEqual(plans[1].id, older.id)
    }

    func testDeletePlanRemovesItAndItsShots() throws {
        let context: ModelContext = try self.makeContext()
        let repository: PlanRepository = PlanRepository(context: context)

        let plan: Plan = try repository.createPlan(name: "Boston")
        plan.shots.append(Shot(sortIndex: 1, title: "Frog Pond"))

        try repository.deletePlan(plan: plan)

        XCTAssertEqual(try repository.fetchAllPlans().count, 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Shot>()), 0)   // 段落也被级联删除
    }

    func testRenamePlanChangesName() throws {
        let context: ModelContext = try self.makeContext()
        let repository: PlanRepository = PlanRepository(context: context)
        
        let plan: Plan = try repository.createPlan(name: "Boston")
        try repository.renamePlan(plan: plan, newName: "NYC")
        let plans: [Plan] = try repository.fetchAllPlans()
        XCTAssertEqual(plans[0].name, "NYC")
    }
}

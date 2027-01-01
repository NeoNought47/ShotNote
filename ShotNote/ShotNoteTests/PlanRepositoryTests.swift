//
//  PlanRepositoryTests.swift
//  ShotNoteTests
//
//  PlanRepository 的单元测试。
//

import XCTest
import SwiftData
@testable import ShotNote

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

    /// 每个测试用一个新的临时文件夹放视频，测试结束后自动删掉
    private func makeVideoStorage() throws -> VideoStorage {
        let directory: URL = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent(UUID().uuidString)
        // addTeardownBlock：这个测试结束后执行，≈ 只对当前测试生效的 @AfterEach
        self.addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)   // try? 表示出错也不管
        }
        return try VideoStorage(directory: directory)
    }

    func testCreatePlanThenFetchReturnsIt() throws {
        // ① 准备：建内存数据库和 repository
        let context: ModelContext = try self.makeContext()
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: PlanRepository = PlanRepository(context: context, videoStorage: videoStorage)

        // ② 操作：新建一个叫 "Boston" 的计划
        let plan: Plan = try repository.createPlan(name: "Boston")
        
        // ③ 检查：fetchAllPlans() 应该返回 1 个计划，名字是 "Boston"
        let plans: [Plan] = try repository.fetchAllPlans()
        
        XCTAssertEqual(plans.count, 1)
        XCTAssertEqual(plans[0].name, "Boston")
    }

    func testFetchAllPlansPutsNewestFirst() throws {
        let context: ModelContext = try self.makeContext()
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: PlanRepository = PlanRepository(context: context, videoStorage: videoStorage)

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
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: PlanRepository = PlanRepository(context: context, videoStorage: videoStorage)

        let plan: Plan = try repository.createPlan(name: "Boston")
        plan.shots.append(Shot(sortIndex: 1, title: "Frog Pond"))

        try repository.deletePlan(plan: plan)

        XCTAssertEqual(try repository.fetchAllPlans().count, 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Shot>()), 0)   // 段落也被级联删除
    }

    func testRenamePlanChangesName() throws {
        let context: ModelContext = try self.makeContext()
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: PlanRepository = PlanRepository(context: context, videoStorage: videoStorage)
        
        let plan: Plan = try repository.createPlan(name: "Boston")
        try repository.renamePlan(plan: plan, newName: "NYC")
        let plans: [Plan] = try repository.fetchAllPlans()
        XCTAssertEqual(plans[0].name, "NYC")
    }

    /// 在存储里放一个假视频文件（测试只关心文件在不在，内容随便）
    private func writeFakeVideo(videoStorage: VideoStorage, fileName: String) throws {
        let data: Data = Data("fake video".utf8)
        try data.write(to: videoStorage.fileURL(fileName: fileName))
    }

    // MARK: - 删除时也删视频文件

    func testDeletePlanAlsoDeletesAllVideoFiles() throws {
        let context: ModelContext = try self.makeContext()
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: PlanRepository = PlanRepository(context: context, videoStorage: videoStorage)
        let plan: Plan = try repository.createPlan(name: "US")
        let shot1: Shot = Shot(sortIndex: 1, title: "MA")
        let shot2: Shot = Shot(sortIndex: 2, title: "NY")
        plan.shots.append(shot1)
        plan.shots.append(shot2)
        shot1.clips.append(Clip(fileName: "a.mov", duration: 5))
        shot2.clips.append(Clip(fileName: "b.mov", duration: 5))
        try self.writeFakeVideo(videoStorage: videoStorage, fileName: "a.mov")
        try self.writeFakeVideo(videoStorage: videoStorage, fileName: "b.mov")

        try repository.deletePlan(plan: plan)

        // 两个段落下的视频文件都被删掉了
        XCTAssertFalse(videoStorage.fileExists(fileName: "a.mov"))
        XCTAssertFalse(videoStorage.fileExists(fileName: "b.mov"))
    }
}

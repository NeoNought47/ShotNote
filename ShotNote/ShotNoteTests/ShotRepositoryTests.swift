//
//  ShotRepositoryTests.swift
//  ShotNoteTests
//
//  ShotRepository 的单元测试，重点检查 sortIndex 始终是 1、2、3…… 连续的。
//

import XCTest
import SwiftData
@testable import ShotNote

@MainActor
final class ShotRepositoryTests: XCTestCase {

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

    /// 把段落按顺序取出来，只留标题，方便检查顺序
    private func titlesInOrder(repository: ShotRepository, plan: Plan) -> [String] {
        var titles: [String] = []
        for shot in repository.fetchShots(plan: plan) {
            titles.append(shot.title)
        }
        return titles
    }

    // MARK: - 增

    func testAddShotPutsItLast() throws {
        let context: ModelContext = try self.makeContext()
        let plan: Plan = Plan(name: "US")
        context.insert(plan)
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ShotRepository = ShotRepository(context: context, videoStorage: videoStorage)

        let ma: Shot = try repository.addShot(plan: plan, title: "MA")
        let ny: Shot = try repository.addShot(plan: plan, title: "NY")
        let nh: Shot = try repository.addShot(plan: plan, title: "NH")

        XCTAssertEqual(ma.sortIndex, 1)
        XCTAssertEqual(ny.sortIndex, 2)
        XCTAssertEqual(nh.sortIndex, 3)
        XCTAssertEqual(self.titlesInOrder(repository: repository, plan: plan), ["MA", "NY", "NH"])
    }

    // MARK: - 删

    func testDeleteShotRenumbersTheRest() throws {
        let context: ModelContext = try self.makeContext()
        let plan: Plan = Plan(name: "US")
        context.insert(plan)
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ShotRepository = ShotRepository(context: context, videoStorage: videoStorage)

        _ = try repository.addShot(plan: plan, title: "MA")   // _ = 表示返回值不需要
        let ny: Shot = try repository.addShot(plan: plan, title: "NY")
        _ = try repository.addShot(plan: plan, title: "NH")
        _ = try repository.addShot(plan: plan, title: "VT")

        try repository.deleteShot(shot: ny)   // 删掉第 2 个

        let shots: [Shot] = repository.fetchShots(plan: plan)
        XCTAssertEqual(shots.count, 3)
        XCTAssertEqual(shots[0].title, "MA")
        XCTAssertEqual(shots[0].sortIndex, 1)
        XCTAssertEqual(shots[1].title, "NH")
        XCTAssertEqual(shots[1].sortIndex, 2)   // 原来是 3
        XCTAssertEqual(shots[2].title, "VT")
        XCTAssertEqual(shots[2].sortIndex, 3)   // 原来是 4
    }

    // MARK: - 排序

    func testReorderShotsRenumbersByNewOrder() throws {
        let context: ModelContext = try self.makeContext()
        let plan: Plan = Plan(name: "US")
        context.insert(plan)
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ShotRepository = ShotRepository(context: context, videoStorage: videoStorage)

        let ma: Shot = try repository.addShot(plan: plan, title: "MA")
        let ny: Shot = try repository.addShot(plan: plan, title: "NY")
        let nh: Shot = try repository.addShot(plan: plan, title: "NH")

        // 用户把 NH 拖到了最前面
        try repository.reorderShots(plan: plan, newOrder: [nh, ma, ny])

        XCTAssertEqual(nh.sortIndex, 1)
        XCTAssertEqual(ma.sortIndex, 2)
        XCTAssertEqual(ny.sortIndex, 3)
        XCTAssertEqual(self.titlesInOrder(repository: repository, plan: plan), ["NH", "MA", "NY"])
    }

    // MARK: - 改

    // ① 准备：同上面三个测试，新增一个标题 "MA" 的段落
    // ② 调用 updateShot，把标题改成 "Boston"，备注改成 "拍天鹅船"
    // ③ 检查：标题和备注都变了，sortIndex 还是 1
    func testUpdateShotChangesTitleAndNote() throws {
        let context: ModelContext = try self.makeContext()
        let plan: Plan = Plan(name: "US")
        context.insert(plan)
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ShotRepository = ShotRepository(context: context, videoStorage: videoStorage)
        
        // 把shot加入repo里面
        let shot1: Shot = try repository.addShot(plan: plan, title: "MA")
        // 在repo里面update shot
        try repository.updateShot(shot: shot1, title: "Boston", note: "拍天鹅船")
        
        XCTAssertEqual(shot1.title, "Boston")
        XCTAssertEqual(shot1.note, "拍天鹅船")
        XCTAssertEqual(shot1.sortIndex, 1)
    }

    /// 在存储里放一个假视频文件（测试只关心文件在不在，内容随便）
    private func writeFakeVideo(videoStorage: VideoStorage, fileName: String) throws {
        let data: Data = Data("fake video".utf8)
        try data.write(to: videoStorage.fileURL(fileName: fileName))
    }

    // MARK: - 删除时也删视频文件

    func testDeleteShotAlsoDeletesItsVideoFiles() throws {
        let context: ModelContext = try self.makeContext()
        let plan: Plan = Plan(name: "US")
        context.insert(plan)
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ShotRepository = ShotRepository(context: context, videoStorage: videoStorage)
        let shot: Shot = try repository.addShot(plan: plan, title: "MA")
        shot.clips.append(Clip(fileName: "a.mov", duration: 5))
        shot.clips.append(Clip(fileName: "b.mov", duration: 5))
        try self.writeFakeVideo(videoStorage: videoStorage, fileName: "a.mov")
        try self.writeFakeVideo(videoStorage: videoStorage, fileName: "b.mov")

        try repository.deleteShot(shot: shot)

        XCTAssertFalse(videoStorage.fileExists(fileName: "a.mov"))
        XCTAssertFalse(videoStorage.fileExists(fileName: "b.mov"))
    }
}

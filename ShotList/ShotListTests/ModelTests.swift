//
//  ModelTests.swift
//  ShotListTests
//
//  数据模型（Plan、Shot、Clip）的单元测试。
//
//  Created by neyonought on 12/20/26.
//

import XCTest
import SwiftData
@testable import ShotList   // 让测试能访问 App 里的类，≈ 测试和源码在同一个 package

@MainActor   // 我们的数据模型都在主线程上用，测试也放在主线程
final class ModelTests: XCTestCase {

    /// 每个测试都用一个全新的"内存数据库"，测试之间互不影响，跑完就丢掉
    private func makeContext() throws -> ModelContext {
        let config: ModelConfiguration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container: ModelContainer = try ModelContainer(
            for: Plan.self, Shot.self, Clip.self,
            configurations: config
        )
        return ModelContext(container)
    }

    // MARK: - Clip.isTrimmed()

    func testClipIsNotTrimmedWhenJustRecorded() {
        let clip: Clip = Clip(fileName: "a.mov", duration: 8)

        XCTAssertFalse(clip.isTrimmed())   // ≈ JUnit 的 assertFalse
    }

    func testClipIsTrimmedWhenStartChanged() {
        let clip: Clip = Clip(fileName: "a.mov", duration: 8)
        clip.trimStart = 1

        XCTAssertTrue(clip.isTrimmed())
    }

    func testClipIsTrimmedWhenEndChanged() {
        let clip: Clip = Clip(fileName: "a.mov", duration: 8)
        clip.trimEnd = 6

        XCTAssertTrue(clip.isTrimmed())
    }

    func testTrimmedDuration() {
        let clip: Clip = Clip(fileName: "a.mov", duration: 8)
        clip.trimStart = 1
        clip.trimEnd = 6

        XCTAssertEqual(clip.trimmedDuration(), 5)   // ≈ assertEquals(5, ...)
    }

    // MARK: - Shot.clipForExport()

    func testClipForExportIsNilWhenNoClips() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = Shot(sortIndex: 1, title: "Frog Pond")
        context.insert(shot)

        XCTAssertNil(shot.clipForExport())   // 规则 3：没拍就跳过
    }

    func testClipForExportUsesSelectedClip() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = Shot(sortIndex: 1, title: "Frog Pond")
        context.insert(shot)

        let older: Clip = Clip(fileName: "older.mov", duration: 5)
        older.recordedAt = Date(timeIntervalSinceNow: -60)   // 一分钟前拍的
        let newer: Clip = Clip(fileName: "newer.mov", duration: 5)
        shot.clips.append(older)
        shot.clips.append(newer)

        shot.selectedClipId = older.id   // 用户选了旧的那条

        XCTAssertEqual(shot.clipForExport()?.fileName, "older.mov")   // 规则 1
    }

    func testClipForExportUsesLatestWhenNothingSelected() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = Shot(sortIndex: 1, title: "Frog Pond")
        context.insert(shot)

        let older: Clip = Clip(fileName: "older.mov", duration: 5)
        older.recordedAt = Date(timeIntervalSinceNow: -60)
        let newer: Clip = Clip(fileName: "newer.mov", duration: 5)
        shot.clips.append(older)
        shot.clips.append(newer)

        XCTAssertEqual(shot.clipForExport()?.fileName, "newer.mov")   // 规则 2
    }

    // MARK: - Plan.sortedShots()

    func testSortedShotsOrdersBySortIndex() throws {
        let context: ModelContext = try self.makeContext()
        let plan: Plan = Plan(name: "Boston Common")
        context.insert(plan)

        // 故意按 2 3 1 4 的顺序加进去
        plan.shots.append(Shot(sortIndex: 2, title: "B"))
        plan.shots.append(Shot(sortIndex: 3, title: "C"))
        plan.shots.append(Shot(sortIndex: 1, title: "A"))
        plan.shots.append(Shot(sortIndex: 4, title: "D"))

        var titles: [String] = []
        for shot in plan.sortedShots() {
            titles.append(shot.title)
        }

        XCTAssertEqual(titles, ["A", "B", "C", "D"])
    }

    // MARK: - 级联删除

    func testDeletingPlanAlsoDeletesShotsAndClips() throws {
        let context: ModelContext = try self.makeContext()
        let plan: Plan = Plan(name: "Boston Common")
        context.insert(plan)
        let shot: Shot = Shot(sortIndex: 1, title: "Frog Pond")
        plan.shots.append(shot)
        shot.clips.append(Clip(fileName: "a.mov", duration: 5))
        try context.save()

        context.delete(plan)
        try context.save()

        // 删了计划，段落和片段都应该没了（deleteRule: .cascade 的效果）
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Shot>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Clip>()), 0)
    }

    // MARK: - Plan.exportableShotCount()

    // TODO: 练习，你来写 testExportableShotCountSkipsShotsWithoutClips
    // ① 建一个计划，加 3 个段落；只给其中 2 个段落各加一条片段（参考上面 clipForExport 的测试）
    // ② 调用 plan.exportableShotCount()
    // ③ 检查结果是 2
    func testExportableShotCountSkipsShotsWithoutClips() throws {
        let context: ModelContext = try self.makeContext()
        let plan: Plan = Plan(name: "US")
        
        let ma: Shot = Shot(sortIndex: 1, title: "MA")
        plan.shots.append(ma)
        ma.clips.append(Clip(fileName: "1.mov", duration: 2.5))
        
        let ny: Shot = Shot(sortIndex: 2, title: "NY")
        plan.shots.append(ny)
        ny.clips.append(Clip(fileName: "2.mov", duration: 10.0))
        
        let nh: Shot = Shot(sortIndex: 3, title: "NH")
        plan.shots.append(nh)
    
        let count: Int = plan.exportableShotCount()
        context.insert(plan)
        
        XCTAssertEqual(count, 2)
        
    }
}

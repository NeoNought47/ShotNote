//
//  ClipRepositoryTests.swift
//  ShotnoteTests
//
//  ClipRepository 的单元测试。
//

import XCTest
import SwiftData
@testable import Shotnote

@MainActor
final class ClipRepositoryTests: XCTestCase {

    private func makeContext() throws -> ModelContext {
        let config: ModelConfiguration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container: ModelContainer = try ModelContainer(
            for: Plan.self, Shot.self, Clip.self,
            configurations: config
        )
        return ModelContext(container)
    }

    /// 建好一个计划和一个段落，返回段落。每个测试都需要，所以抽成一个方法
    private func makeShot(context: ModelContext) -> Shot {
        let plan: Plan = Plan(name: "US")
        context.insert(plan)
        let shot: Shot = Shot(sortIndex: 1, title: "MA")
        plan.shots.append(shot)
        return shot
    }

    // MARK: - 增

    func testAddClipAttachesItToShot() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let repository: ClipRepository = ClipRepository(context: context)

        let clip: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 8)

        XCTAssertEqual(repository.fetchClips(shot: shot).count, 1)
        XCTAssertEqual(clip.shot?.id, shot.id)   // 关系的另一头也自动设好了
        XCTAssertEqual(clip.trimEnd, 8)          // 刚拍完默认不裁剪
    }

    // MARK: - 选中

    func testSelectClipSetsSelectedClipId() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let repository: ClipRepository = ClipRepository(context: context)
        let first: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 8)
        _ = try repository.addClip(shot: shot, fileName: "b.mov", duration: 8)

        try repository.selectClip(clip: first)

        XCTAssertEqual(shot.selectedClipId, first.id)
        XCTAssertEqual(shot.clipForExport()?.fileName, "a.mov")
    }

    // MARK: - 裁剪

    func testTrimClipSavesRange() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let repository: ClipRepository = ClipRepository(context: context)
        let clip: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 10)

        try repository.trimClip(clip: clip, start: 2, end: 8)

        XCTAssertEqual(clip.trimStart, 2)
        XCTAssertEqual(clip.trimEnd, 8)
        XCTAssertEqual(clip.trimmedDuration(), 6)
    }

    func testTrimClipRejectsInvalidRange() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let repository: ClipRepository = ClipRepository(context: context)
        let clip: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 10)

        // XCTAssertThrowsError：检查这行代码"应该"抛异常，≈ JUnit 的 assertThrows
        XCTAssertThrowsError(try repository.trimClip(clip: clip, start: 8, end: 2))    // 起点比终点大
        XCTAssertThrowsError(try repository.trimClip(clip: clip, start: 0, end: 12))   // 超过视频时长

        // 失败后片段没有被改动
        XCTAssertFalse(clip.isTrimmed())
    }

    // MARK: - 删

    func testDeletingSelectedClipClearsSelection() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let repository: ClipRepository = ClipRepository(context: context)
        let clip: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 8)
        try repository.selectClip(clip: clip)

        try repository.deleteClip(clip: clip)

        XCTAssertNil(shot.selectedClipId)
        XCTAssertEqual(repository.fetchClips(shot: shot).count, 0)
    }

    // ① 新增两条片段 "a.mov" 和 "b.mov"，再把 b 的 recordedAt 改成一分钟前（参考 ModelTests 里的写法）
    // ② 调用 fetchClips
    // ③ 检查：第一条是 "b.mov"，第二条是 "a.mov"（早拍的在前）】
    func testFetchClipsOrdersByRecordedAt() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let repository: ClipRepository = ClipRepository(context: context)
        let clip1: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 8)
        let clip2: Clip = try repository.addClip(shot: shot, fileName: "b.mov", duration: 6)
        clip2.recordedAt = Date(timeIntervalSinceNow: -60)
        
        let clips: [Clip] = repository.fetchClips(shot: shot)
        XCTAssertEqual(clips[0].fileName, "b.mov")
        XCTAssertEqual(clips[1].fileName, "a.mov")
    }
}

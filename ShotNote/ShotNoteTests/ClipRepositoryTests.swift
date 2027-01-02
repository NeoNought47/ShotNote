//
//  ClipRepositoryTests.swift
//  ShotNoteTests
//
//  ClipRepository 的单元测试。
//

import XCTest
import SwiftData
@testable import ShotNote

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
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ClipRepository = ClipRepository(context: context, videoStorage: videoStorage)

        let clip: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 8)

        XCTAssertEqual(repository.fetchClips(shot: shot).count, 1)
        XCTAssertEqual(clip.shot?.id, shot.id)   // 关系的另一头也自动设好了
        XCTAssertEqual(clip.trimEnd, 8)          // 刚拍完默认不裁剪
    }

    // MARK: - Keep（重拍替换）

    func testKeepClipOnEmptyShotAddsClip() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ClipRepository = ClipRepository(context: context, videoStorage: videoStorage)

        let clip: Clip = try repository.keepClip(shot: shot, fileName: "a.mov", duration: 8)

        XCTAssertEqual(repository.fetchClips(shot: shot).count, 1)
        XCTAssertEqual(clip.shot?.id, shot.id)
    }

    func testKeepClipReplacesOldClip() throws {
        // 准备：段落里已经有一条 a.mov，而且被选中了
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ClipRepository = ClipRepository(context: context, videoStorage: videoStorage)
        let oldClip: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 8)
        try self.writeFakeVideo(videoStorage: videoStorage, fileName: "a.mov")
        try repository.selectClip(clip: oldClip)

        // 操作：重拍了 b.mov，点 Keep
        _ = try repository.keepClip(shot: shot, fileName: "b.mov", duration: 6)

        // 检查：只剩 b.mov，旧文件删了，选中也清空了
        let clips: [Clip] = repository.fetchClips(shot: shot)
        XCTAssertEqual(clips.count, 1)
        XCTAssertEqual(clips[0].fileName, "b.mov")
        XCTAssertFalse(videoStorage.fileExists(fileName: "a.mov"))
        XCTAssertNil(shot.selectedClipId)
        XCTAssertEqual(shot.clipForExport()?.fileName, "b.mov")
    }

    // MARK: - 选中

    func testSelectClipSetsSelectedClipId() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ClipRepository = ClipRepository(context: context, videoStorage: videoStorage)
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
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ClipRepository = ClipRepository(context: context, videoStorage: videoStorage)
        let clip: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 10)

        try repository.trimClip(clip: clip, start: 2, end: 8)

        XCTAssertEqual(clip.trimStart, 2)
        XCTAssertEqual(clip.trimEnd, 8)
        XCTAssertEqual(clip.trimmedDuration(), 6)
    }

    func testTrimClipRejectsInvalidRange() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ClipRepository = ClipRepository(context: context, videoStorage: videoStorage)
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
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ClipRepository = ClipRepository(context: context, videoStorage: videoStorage)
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
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ClipRepository = ClipRepository(context: context, videoStorage: videoStorage)
        let clip1: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 8)
        let clip2: Clip = try repository.addClip(shot: shot, fileName: "b.mov", duration: 6)
        clip2.recordedAt = Date(timeIntervalSinceNow: -60)
        
        let clips: [Clip] = repository.fetchClips(shot: shot)
        XCTAssertEqual(clips[0].fileName, "b.mov")
        XCTAssertEqual(clips[1].fileName, "a.mov")
    }

    /// 在存储里放一个假视频文件（测试只关心文件在不在，内容随便）
    private func writeFakeVideo(videoStorage: VideoStorage, fileName: String) throws {
        let data: Data = Data("fake video".utf8)
        try data.write(to: videoStorage.fileURL(fileName: fileName))
    }

    // MARK: - 删除时也删视频文件

    func testDeleteClipAlsoDeletesVideoFile() throws {
        let context: ModelContext = try self.makeContext()
        let shot: Shot = self.makeShot(context: context)
        let videoStorage: VideoStorage = try self.makeVideoStorage()
        let repository: ClipRepository = ClipRepository(context: context, videoStorage: videoStorage)
        let clip: Clip = try repository.addClip(shot: shot, fileName: "a.mov", duration: 8)
        try self.writeFakeVideo(videoStorage: videoStorage, fileName: "a.mov")

        try repository.deleteClip(clip: clip)

        XCTAssertFalse(videoStorage.fileExists(fileName: "a.mov"))
    }
}

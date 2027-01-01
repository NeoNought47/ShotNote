//
//  VideoStorageTests.swift
//  ShotNoteTests
//
//  VideoStorage 的单元测试。用一个临时文件夹，测试完删掉，不碰 App 真正的视频。
//
//  Created by neyonought on 12/26/26.
//

import XCTest
@testable import ShotNote

final class VideoStorageTests: XCTestCase {

    /// 每个测试用一个全新的临时文件夹
    private var tempDirectory: URL = URL(fileURLWithPath: NSTemporaryDirectory())

    override func setUpWithError() throws {   // ≈ JUnit 的 @BeforeEach
        self.tempDirectory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent(UUID().uuidString)
    }

    override func tearDownWithError() throws {   // ≈ JUnit 的 @AfterEach
        try? FileManager.default.removeItem(at: self.tempDirectory)   // try? 表示出错也不管
    }

    /// 在存储里放一个假视频文件（内容随便写几个字，测试只关心文件在不在）
    private func writeFakeVideo(storage: VideoStorage, fileName: String) throws {
        let data: Data = Data("fake video".utf8)
        try data.write(to: storage.fileURL(fileName: fileName))
    }

    func testInitCreatesDirectory() throws {
        _ = try VideoStorage(directory: self.tempDirectory)

        XCTAssertTrue(FileManager.default.fileExists(atPath: self.tempDirectory.path))
    }

    func testMakeNewFileNameIsUniqueMov() throws {
        let storage: VideoStorage = try VideoStorage(directory: self.tempDirectory)

        let first: String = storage.makeNewFileName()
        let second: String = storage.makeNewFileName()

        XCTAssertNotEqual(first, second)          // 两次不一样
        XCTAssertTrue(first.hasSuffix(".mov"))    // 以 .mov 结尾
    }

    func testFileURLIsInsideDirectory() throws {
        let storage: VideoStorage = try VideoStorage(directory: self.tempDirectory)

        let url: URL = storage.fileURL(fileName: "a.mov")

        XCTAssertEqual(url.lastPathComponent, "a.mov")
        XCTAssertEqual(url.deletingLastPathComponent().path, self.tempDirectory.path)
    }

    func testDeleteFileRemovesIt() throws {
        let storage: VideoStorage = try VideoStorage(directory: self.tempDirectory)
        try self.writeFakeVideo(storage: storage, fileName: "a.mov")
        XCTAssertTrue(storage.fileExists(fileName: "a.mov"))

        try storage.deleteFile(fileName: "a.mov")

        XCTAssertFalse(storage.fileExists(fileName: "a.mov"))
    }

    func testDeleteMissingFileDoesNotThrow() throws {
        let storage: VideoStorage = try VideoStorage(directory: self.tempDirectory)

        // XCTAssertNoThrow：检查这行"不应该"抛异常
        XCTAssertNoThrow(try storage.deleteFile(fileName: "not-there.mov"))
    }
}

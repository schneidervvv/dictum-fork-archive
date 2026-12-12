import AppKit
import XCTest
@testable import TypeWhisper

/// 通用页「润色结果保留在剪贴板」：打开时听写结束后剪贴板是插入的最终文字，关闭时恢复听写前的剪贴板。
/// 文本插入走测试替身的私有剪贴板，不产生全局输入。
@MainActor
final class KeepPolishedTextOnClipboardTests: DictationSessionTestCase {
    private let previousClipboard = "听写前复制的内容"

    private func dictate(_ fixture: DictationSessionFixture, mode: DictationMode) async throws -> String {
        fixture.pasteboard.clearContents()
        fixture.pasteboard.setString(previousClipboard, forType: .string)
        let session = await fixture.startFromAPI(mode: mode)
        _ = fixture.model.apiStopRecording()
        let snapshot = try await fixture.waitUntilCompleted(session)
        XCTAssertEqual(snapshot?.status, .completed)
        // 未核对的粘贴在 350 ms 后恢复剪贴板；多等一段时间，确认打开开关时没有恢复。
        try await Task.sleep(for: .milliseconds(800))
        return try XCTUnwrap(fixture.history.recentRecords.first?.finalText)
    }

    func testSwitchIsOffWhenNeverSet() throws {
        let suite = "dictum-keep-clipboard-\(UUID().uuidString)"
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        XCTAssertTrue(DictationViewModel.loadPreserveClipboard(defaults: defaults))
    }

    func testOnLeavesPolishedTextOnClipboard() async throws {
        let fixture = try makeFixture()
        fixture.chain.reply = .success("会议改到四点。")
        fixture.model.keepPolishedTextOnClipboard = true

        let inserted = try await dictate(fixture, mode: .dictation)

        XCTAssertEqual(inserted, "会议改到四点。")
        XCTAssertEqual(fixture.pasteboard.string(forType: .string), inserted)
        XCTAssertFalse(UserDefaults.standard.bool(forKey: UserDefaultsKeys.preserveClipboard))
    }

    func testOnLeavesTranslationOnClipboard() async throws {
        let fixture = try makeFixture()
        fixture.chain.reply = .success("会議は四時に変更します。")
        fixture.model.keepPolishedTextOnClipboard = true

        let inserted = try await dictate(fixture, mode: .translation)

        XCTAssertEqual(inserted, "会議は四時に変更します。")
        XCTAssertEqual(fixture.pasteboard.string(forType: .string), inserted)
    }

    func testOffRestoresPreviousClipboard() async throws {
        let fixture = try makeFixture()
        fixture.chain.reply = .success("会议改到四点。")
        fixture.model.keepPolishedTextOnClipboard = false

        let inserted = try await dictate(fixture, mode: .dictation)

        XCTAssertEqual(inserted, "会议改到四点。")
        XCTAssertEqual(fixture.pasteboard.string(forType: .string), previousClipboard)
        XCTAssertTrue(UserDefaults.standard.bool(forKey: UserDefaultsKeys.preserveClipboard))
    }
}

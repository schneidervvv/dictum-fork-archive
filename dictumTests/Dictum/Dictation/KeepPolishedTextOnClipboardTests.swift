import AppKit
import ApplicationServices
import XCTest
@testable import TypeWhisper

/// 通用页「润色结果保留在剪贴板」：打开时听写结束后剪贴板是插入的最终文字，关闭时恢复听写前的剪贴板。
/// 开关只管听写和翻译会话；提示词面板和工作流快捷键仍按原有的 `preserveClipboard` 处理。
/// 文本插入走测试替身的私有剪贴板，不产生全局输入。
@MainActor
final class KeepPolishedTextOnClipboardTests: DictationSessionTestCase {
    private let previousClipboard = "听写前复制的内容"

    /// 每次模拟粘贴时剪贴板里的文字，也就是实际插入的文字。
    private final class PastedTexts {
        var texts: [String] = []
    }

    private func capturePastes(_ fixture: DictationSessionFixture) -> PastedTexts {
        let pasted = PastedTexts()
        let pasteboard = fixture.pasteboard
        fixture.insertion.pasteSimulatorOverride = {
            pasted.texts.append(pasteboard.string(forType: .string) ?? "")
        }
        return pasted
    }

    private func dictate(_ fixture: DictationSessionFixture, mode: DictationMode) async throws {
        fixture.pasteboard.clearContents()
        fixture.pasteboard.setString(previousClipboard, forType: .string)
        let session = await fixture.startFromAPI(mode: mode)
        _ = fixture.model.apiStopRecording()
        let snapshot = try await fixture.waitUntilCompleted(session)
        XCTAssertEqual(snapshot?.status, .completed)
        // 未核对的粘贴在 350 ms 后恢复剪贴板；多等一段时间，确认打开开关时没有恢复。
        try await Task.sleep(for: .milliseconds(800))
    }

    func testSwitchIsOffAndPaletteSettingUnchangedWhenNeverSet() throws {
        UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.keepPolishedTextOnClipboard)
        UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.preserveClipboard)
        let fixture = try makeFixture()

        XCTAssertFalse(fixture.model.keepPolishedTextOnClipboard)
        // 提示词面板和工作流快捷键读取 `preserveClipboard`：没有存过值时仍是 false，插入失败时照旧复制结果。
        XCTAssertFalse(fixture.model.preserveClipboard)

        fixture.model.keepPolishedTextOnClipboard = true
        fixture.model.keepPolishedTextOnClipboard = false
        XCTAssertFalse(fixture.model.preserveClipboard)
        XCTAssertNil(UserDefaults.standard.object(forKey: UserDefaultsKeys.preserveClipboard))
        XCTAssertEqual(UserDefaults.standard.object(forKey: UserDefaultsKeys.keepPolishedTextOnClipboard) as? Bool, false)
    }

    func testDefaultRestoresPreviousClipboard() async throws {
        UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.keepPolishedTextOnClipboard)
        let fixture = try makeFixture()
        fixture.chain.reply = .success("会议改到四点。")
        let pasted = capturePastes(fixture)

        try await dictate(fixture, mode: .dictation)

        XCTAssertEqual(pasted.texts, ["会议改到四点。"])
        XCTAssertEqual(fixture.pasteboard.string(forType: .string), previousClipboard)
    }

    func testOnLeavesPolishedTextOnClipboard() async throws {
        let fixture = try makeFixture()
        fixture.chain.reply = .success("会议改到四点。")
        fixture.model.keepPolishedTextOnClipboard = true
        let pasted = capturePastes(fixture)

        try await dictate(fixture, mode: .dictation)

        XCTAssertEqual(pasted.texts, ["会议改到四点。"])
        XCTAssertEqual(fixture.pasteboard.string(forType: .string), pasted.texts.last)
    }

    func testOnLeavesTranslationOnClipboard() async throws {
        let fixture = try makeFixture()
        fixture.chain.reply = .success("会議は四時に変更します。")
        fixture.model.keepPolishedTextOnClipboard = true
        let pasted = capturePastes(fixture)

        try await dictate(fixture, mode: .translation)

        XCTAssertEqual(pasted.texts, ["会議は四時に変更します。"])
        XCTAssertEqual(fixture.pasteboard.string(forType: .string), pasted.texts.last)
    }

    func testOffRestoresPreviousClipboard() async throws {
        let fixture = try makeFixture()
        fixture.chain.reply = .success("会议改到四点。")
        fixture.model.keepPolishedTextOnClipboard = false
        let pasted = capturePastes(fixture)

        try await dictate(fixture, mode: .dictation)

        XCTAssertEqual(pasted.texts, ["会议改到四点。"])
        XCTAssertEqual(fixture.pasteboard.string(forType: .string), previousClipboard)
    }

    /// 实时字段转写把文字直接写进输入框，不经过粘贴；开关打开时剪贴板同样留下最终文字。
    func testOnLeavesLiveFieldTextOnClipboard() async throws {
        let fixture = try makeFixture()
        fixture.chain.reply = .success("会议改到四点。")
        fixture.model.keepPolishedTextOnClipboard = true
        fixture.model.liveFieldTranscriptEnabled = true
        defer { fixture.model.liveFieldTranscriptEnabled = false }
        let pasted = capturePastes(fixture)
        let field = LiveField(fixture.insertion)

        try await dictate(fixture, mode: .dictation)

        XCTAssertEqual(field.value, "会议改到四点。")
        XCTAssertEqual(pasted.texts, [], "实时字段定稿没有粘贴")
        XCTAssertEqual(fixture.pasteboard.string(forType: .string), field.value)
    }

    func testOffKeepsPreviousClipboardForLiveField() async throws {
        let fixture = try makeFixture()
        fixture.chain.reply = .success("会议改到四点。")
        fixture.model.keepPolishedTextOnClipboard = false
        fixture.model.liveFieldTranscriptEnabled = true
        defer { fixture.model.liveFieldTranscriptEnabled = false }
        let field = LiveField(fixture.insertion)

        try await dictate(fixture, mode: .dictation)

        XCTAssertEqual(field.value, "会议改到四点。")
        XCTAssertEqual(fixture.pasteboard.string(forType: .string), previousClipboard)
    }

    /// 首次润色失败后重试成功并在原位置替换：开关打开时剪贴板留下重试后的文字。
    func testOnLeavesRetriedTextOnClipboardAfterInPlaceReplacement() async throws {
        let fixture = try makeFixture()
        fixture.model.keepPolishedTextOnClipboard = true
        let field = LiveField(fixture.insertion, value: "备注：嗯，会议四点开始。")
        let raw = "嗯，会议四点开始。"
        fixture.pasteboard.clearContents()
        fixture.pasteboard.setString(raw, forType: .string)

        fixture.model.recordPolishFailure(
            reason: "请求超时", text: raw, handler: { _ in "会议四点开始。" }, finish: { $0 },
            snapshot: .init(rawTranscript: raw, insertedText: raw, transcriptionID: UUID(), timestamp: Date(),
                            applicationBundleIdentifier: "com.apple.Notes", element: field.element,
                            caretLocation: field.selection.location, value: field.value))
        fixture.model.retryPolish()
        try await fixture.wait(upTo: 3) { fixture.model.polishFailure == nil }

        XCTAssertEqual(field.value, "备注：会议四点开始。")
        XCTAssertEqual(fixture.model.actionFeedbackMessage, String(localized: "polish.retry.replaced", table: "DictumStyle"))
        XCTAssertEqual(fixture.pasteboard.string(forType: .string), "会议四点开始。")
        fixture.model.dismissActionFeedback()
    }

    /// 一个可以通过辅助功能读写的输入框，属于 Notes（进程 4242）。
    @MainActor
    private final class LiveField {
        let element = AXUIElementCreateApplication(4242)
        var value: String
        var selection: NSRange

        init(_ insertion: TextInsertionService, value: String = "") {
            self.value = value
            selection = NSRange(location: (value as NSString).length, length: 0)
            let element = element
            insertion.focusedTextElementOverride = { element }
            insertion.liveFieldTargetEligibilityOverride = { _ in true }
            insertion.liveFieldElementProcessIdentifierOverride = { _ in 4242 }
            insertion.liveFieldApplicationMetadataOverride = { _ in ("Notes", "com.apple.Notes", nil) }
            insertion.liveFieldApplicationValidationOverride = { pid, bundleId in
                pid == 4242 && bundleId == "com.apple.Notes"
            }
            insertion.focusedTextStateOverride = { [weak self] _ in
                self.map { (value: $0.value, selectedText: nil, selectedRange: $0.selection) }
            }
            insertion.setSelectedRangeOverride = { [weak self] _, range in
                self?.selection = range
                return self != nil
            }
            insertion.insertTextAtOverride = { [weak self] _, text in
                guard let field = self else { return false }
                field.value = (field.value as NSString).replacingCharacters(in: field.selection, with: text)
                field.selection = NSRange(location: field.selection.location + (text as NSString).length, length: 0)
                return true
            }
        }
    }
}

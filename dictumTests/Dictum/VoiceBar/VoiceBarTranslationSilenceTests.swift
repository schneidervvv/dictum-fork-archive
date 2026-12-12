import AppKit
import SwiftUI
import XCTest
@testable import TypeWhisper

/// 翻译会话中出现无声提醒：语言按钮保留，已打开的目标语言菜单所在的按钮不被重建。
@MainActor
final class VoiceBarTranslationSilenceTests: XCTestCase {
    private let warning = "No sound in 5 s. Check your microphone."
    private let pair = TranslationPair(spoken: "zh-Hans", target: "en")

    func testTranslationSessionKeepsLanguageChipWhileReminderShows() {
        var input = VoiceBarState.Input()
        input.activity = .recording
        input.translation = true
        input.silenceWarning = warning
        let state = VoiceBarState.derive(input)

        XCTAssertEqual(state, .silentInput(warning, translation: true))
        XCTAssertTrue(state.showsLanguageChip)
        XCTAssertEqual(state.translationSilenceMessage, warning)

        let presentation = VoiceBarPresentation()
        presentation.translationPair = pair
        presentation.state = .translating
        let view = host(presentation)
        let chipBefore = languageChip(in: view)
        XCTAssertNotNil(chipBefore)

        presentation.state = state
        view.layoutSubtreeIfNeeded()
        XCTAssertIdentical(languageChip(in: view), chipBefore)
        // 提醒文字在按钮行上方占一行，语音条保持 460pt 宽。
        XCTAssertEqual(presentation.contentSize, NSSize(width: 460, height: 82))

        presentation.state = .translating
        view.layoutSubtreeIfNeeded()
        XCTAssertIdentical(languageChip(in: view), chipBefore)
    }

    func testOpenTargetMenuKeepsItsButtonWhenReminderShows() {
        var input = VoiceBarState.Input()
        input.activity = .recording
        input.translation = true
        input.targetMenuOpen = true
        XCTAssertEqual(VoiceBarState.derive(input), .targetMenu)
        input.silenceWarning = warning
        let state = VoiceBarState.derive(input)
        XCTAssertEqual(state, .silentInput(warning, translation: true))

        let presentation = VoiceBarPresentation()
        presentation.translationPair = pair
        presentation.targetMenuOpen = true
        presentation.state = .targetMenu
        let view = host(presentation)
        let chipBefore = languageChip(in: view)
        XCTAssertNotNil(chipBefore)

        presentation.state = state
        view.layoutSubtreeIfNeeded()
        XCTAssertIdentical(languageChip(in: view), chipBefore)
        XCTAssertTrue(presentation.targetMenuOpen)
    }

    func testDictationReminderHasNoLanguageChip() {
        var input = VoiceBarState.Input()
        input.activity = .recording
        input.silenceWarning = warning
        let state = VoiceBarState.derive(input)
        XCTAssertEqual(state, .silentInput(warning, translation: false))
        XCTAssertFalse(state.showsLanguageChip)
        XCTAssertNil(state.translationSilenceMessage)

        let presentation = VoiceBarPresentation()
        presentation.state = state
        let view = host(presentation)
        XCTAssertNil(languageChip(in: view))
        XCTAssertEqual(presentation.contentSize, NSSize(width: 460, height: 44))
    }

    private func host(_ presentation: VoiceBarPresentation) -> NSHostingView<VoiceBarView> {
        presentation.isPresented = true
        let view = NSHostingView(rootView: VoiceBarView(model: presentation))
        view.frame = NSRect(x: 0, y: 0, width: 460, height: 126)
        view.layoutSubtreeIfNeeded()
        return view
    }

    private func languageChip(in view: NSView) -> NSButton? {
        if let button = view as? NSButton, button.title.contains("→") { return button }
        for subview in view.subviews {
            if let button = languageChip(in: subview) { return button }
        }
        return nil
    }
}

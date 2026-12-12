import XCTest
@testable import TypeWhisper

/// 语音条和旧指示器上的提示条：报错停留 8 秒，菜单栏和本机接口可以随时开始新的听写，「已取消」的恢复窗口除外。
@MainActor
final class FeedbackBannerTimingTests: DictationSessionTestCase {
    func testMenuBarStartReplacesATimedError() async throws {
        let fixture = try makeFixture()
        fixture.model.undoLastDictation()
        XCTAssertEqual(fixture.model.state, .inserting)
        XCTAssertTrue(fixture.model.actionFeedbackIsError)
        XCTAssertTrue(fixture.model.canStartAPIRecording, "菜单栏的「开始翻译」在报错期间可用")

        let session = await fixture.startFromAPI(mode: .translation)
        XCTAssertEqual(fixture.model.state, .recording)
        XCTAssertEqual(fixture.model.sessionMode, .translation)
        XCTAssertNil(fixture.model.actionFeedbackMessage)

        _ = fixture.model.apiStopRecording()
        _ = try await fixture.waitUntilCompleted(session)
    }

    func testStartWaitsForTheCancelledRestoreWindow() async throws {
        let fixture = try makeFixture()
        _ = await fixture.startFromAPI(mode: .dictation)
        fixture.model.cancelFromVoiceBar()
        XCTAssertEqual(fixture.model.state, .inserting)
        XCTAssertNotNil(fixture.model.cancelledRecordingDeadline)

        XCTAssertFalse(fixture.model.canStartAPIRecording, "「已取消 · 恢复」的 3 秒内不开始新的听写")
        _ = fixture.model.apiStartRecording()
        XCTAssertEqual(fixture.model.state, .inserting)
        XCTAssertNotNil(fixture.model.cancelledRecordingDeadline)
    }

    func testRetryOutcomeReplacesThePolishFailureOnTheVoiceBar() async throws {
        let fixture = try makeFixture()
        fixture.chain.reply = .failure(DictationSessionFixture.ProviderFailure())
        let session = await fixture.startFromAPI(mode: .dictation)
        _ = fixture.model.apiStopRecording()
        _ = try await fixture.waitUntilCompleted(session)
        let presentation = VoiceBarPresentation()
        presentation.refresh(fixture.model)
        let failureState = presentation.state
        XCTAssertNotNil(failureState.feedbackLifetime, "润色失败显示为限时提示：\(failureState)")

        fixture.chain.reply = .success("Polished.")
        fixture.model.retryPolish()
        try await fixture.wait(upTo: 3) { fixture.model.polishFailure == nil && fixture.model.actionFeedbackMessage != nil }
        presentation.refresh(fixture.model)

        XCTAssertEqual(fixture.model.state, .inserting)
        XCTAssertEqual(presentation.state, .copied, "重试结果立刻替换失败提示")
        fixture.model.dismissActionFeedback()
    }

    func testNoSpeechMessagesStayEightSeconds() async throws {
        let tooShort = try makeFixture()
        tooShort.recorded.samples = Array(repeating: 0.25, count: 100)
        let silent = try makeFixture()
        silent.recorded.samples = Array(repeating: 0, count: Int(AudioRecordingService.targetSampleRate) / 2)
        let unrecognized = try makeFixture()
        unrecognized.engine.text = ""
        let cases: [(fixture: DictationSessionFixture, message: String)] = [
            (tooShort, String(localized: "Too short, hold the hotkey a bit longer")),
            (silent, String(localized: "No speech detected")),
            (unrecognized, String(localized: "No speech recognized")),
        ]

        let start = Date()
        for (fixture, _) in cases {
            let session = await fixture.startFromAPI(mode: .dictation)
            _ = fixture.model.apiStopRecording()
            try await fixture.wait(upTo: 3) { fixture.model.apiDictationSession(id: session)?.status == .failed }
        }
        for (fixture, message) in cases {
            XCTAssertEqual(fixture.model.actionFeedbackMessage, message)
        }

        try await Task.sleep(for: .seconds(max(0, 7.5 - Date().timeIntervalSince(start))))
        for (fixture, message) in cases {
            XCTAssertEqual(fixture.model.state, .inserting, "\(message) 停留 8 秒")
        }
        try await cases[0].fixture.wait(upTo: 4) { cases.allSatisfy { $0.fixture.model.state == .idle } }
        for (fixture, message) in cases {
            XCTAssertEqual(fixture.model.state, .idle, "\(message) 8 秒后消失")
        }
    }
}

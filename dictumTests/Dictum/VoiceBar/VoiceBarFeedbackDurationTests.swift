import XCTest
@testable import TypeWhisper

@MainActor
final class VoiceBarFeedbackDurationTests: XCTestCase {
    func testErrorsStayEightSecondsAndSuccessesKeepTheirTimes() {
        let errors: [VoiceBarState] = [.recoveredError, .translationFailed, .noAI, .noSpeech]
        for state in errors {
            XCTAssertEqual(state.feedbackLifetime, 8, "\(state)")
        }
        XCTAssertEqual(VoiceBarState.inserted(count: 3).feedbackLifetime, 1.2)
        XCTAssertEqual(VoiceBarState.copied.feedbackLifetime, 3)
        XCTAssertEqual(VoiceBarState.blockingError("m", page: .general).feedbackLifetime, .infinity)
        XCTAssertEqual(VoiceBarState.modelFailed("m").feedbackLifetime, .infinity)
    }

    func testPolishFailureStaysOnTheBarForEightSeconds() async throws {
        let dictation = DictationViewModel.shared
        defer {
            dictation.actionFeedbackMessage = nil
            dictation.actionFeedbackIcon = nil
            dictation.state = .idle
        }
        dictation.state = .inserting
        dictation.actionFeedbackIsError = false
        dictation.actionFeedbackIcon = "exclamationmark.triangle.fill"
        dictation.actionFeedbackMessage = "AI post-processing failed — raw transcription inserted"
        let presentation = VoiceBarPresentation()
        let start = Date()
        presentation.refresh(dictation)
        XCTAssertEqual(presentation.state, .recoveredError)

        var remainedAt: TimeInterval = 0
        while presentation.isActive, Date().timeIntervalSince(start) < 12 {
            try await Task.sleep(for: .milliseconds(50))
            presentation.refresh(dictation)
            if presentation.isActive { remainedAt = Date().timeIntervalSince(start) }
        }
        XCTAssertFalse(presentation.isActive)
        XCTAssertGreaterThan(remainedAt, 7.5)
        XCTAssertLessThan(Date().timeIntervalSince(start), 9.5)
    }
}

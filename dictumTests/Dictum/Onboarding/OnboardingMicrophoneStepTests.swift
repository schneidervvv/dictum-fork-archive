#if DEBUG
import AppKit
import SwiftUI
import XCTest
@testable import TypeWhisper

@MainActor
final class OnboardingMicrophoneStepTests: XCTestCase {
    private var window: NSWindow?
    private var directory: URL?
    private var recorder: AudioRecordingService { ServiceContainer.shared.audioRecordingService }

    override func tearDown() async throws {
        window?.contentView = nil
        window?.close()
        window = nil
        // 先等待视图退出时的异步清理，避免同时停止同一段录音。
        try await wait(upTo: .seconds(1)) { !self.recorder.isRecording }
        if recorder.isRecording {
            _ = await recorder.stopRecording(policy: .immediate)
        }
        recorder.discardActiveRecoveryRecording()
        DictumDebugAudioConfiguration.select(nil)
        if let directory { TestSupport.remove(directory) }
        try await super.tearDown()
    }

    func testSpeechEnablesContinueWhileMeterUpdates() async throws {
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "cancel-restore", withExtension: "wav"))
        let speech = try await AudioFileService().loadAudioSamples(from: fixture)
        try await showMicrophoneStep(samples: speech + speech)

        try await wait(upTo: .seconds(5)) { self.continueEnabled == true }
        XCTAssertGreaterThan(recorder.peakRawAudioLevel, 0.01)
        XCTAssertTrue(hasText(String(localized: "Sounds great", table: "DictumHome")), "讲话后应显示听得很清楚")
        XCTAssertEqual(continueEnabled, true, "讲话后应能继续")
    }

    func testSilenceKeepsContinueDisabledAndShowsWarningAfterInputEnds() async throws {
        try await showMicrophoneStep(samples: Array(repeating: 0, count: 32_000))

        let warning = String(localized: "No sound yet. Try another microphone.", table: "DictumHome")
        try await wait(upTo: .seconds(10)) { self.hasText(warning) || self.continueEnabled == true }
        XCTAssertTrue(hasText(warning), "静音文件播放结束后仍应显示超时提示")
        XCTAssertEqual(continueEnabled, false)
    }

    private func showMicrophoneStep(samples: [Float]) async throws {
        let directory = try TestSupport.makeTemporaryDirectory()
        self.directory = directory
        let audio = directory.appendingPathComponent("input.wav")
        try WavEncoder.encode(samples).write(to: audio)
        DictumDebugAudioConfiguration.select(audio)

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 540),
                              styleMask: [.titled], backing: .buffered, defer: false)
        self.window = window
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        let view = DictumOnboardingView(initialStep: OnboardingStep.microphone)
            .environment(\.accessibilityEnabled, true)
        window.contentView = NSHostingView(rootView: view)
        window.orderBack(nil)
        try await wait(upTo: .seconds(3)) { self.recorder.isRecording && self.continueEnabled != nil }
        XCTAssertTrue(recorder.isRecording)
        XCTAssertTrue(hasText(String(localized: "Listening for sound…", table: "DictumHome")))
        XCTAssertEqual(continueEnabled, false)
    }

    private var continueEnabled: Bool? {
        let title = String(localized: "Continue", table: "DictumHome")
        let button = elements.first { $0.accessibilityRole?() == .button && $0.accessibilityLabel?() == title }
        return button?.isAccessibilityEnabled?()
    }

    private func hasText(_ text: String) -> Bool {
        elements.contains { element in
            guard element.accessibilityRole?() == .staticText else { return false }
            let value: String? = element.accessibilityValue?()
            return value == text
        }
    }

    private var elements: [AnyObject] {
        (window?.contentView?.accessibilityChildren() ?? []).map { $0 as AnyObject }
    }

    private func wait(upTo timeout: Duration, until ready: () -> Bool) async throws {
        let deadline = ContinuousClock.now + timeout
        while !ready() && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}
#endif

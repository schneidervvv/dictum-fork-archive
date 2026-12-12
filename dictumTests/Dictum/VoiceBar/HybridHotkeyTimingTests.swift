import AppKit
import XCTest
@testable import TypeWhisper

final class HybridHotkeyTimingTests: XCTestCase {
    func testReleaseBeforeThresholdKeepsToggleRecording() {
        XCTAssertTrue(HotkeyService.isHybridTap(heldFor: 0.34, threshold: 0.35))
        XCTAssertTrue(HotkeyService.isHybridTap(heldFor: 0.5, threshold: 0.6))
    }

    func testReleaseAtOrAfterThresholdStopsPushToTalkRecording() {
        XCTAssertFalse(HotkeyService.isHybridTap(heldFor: 0.35, threshold: 0.35))
        XCTAssertFalse(HotkeyService.isHybridTap(heldFor: 0.6, threshold: 0.6))
        XCTAssertFalse(HotkeyService.isHybridTap(heldFor: 0.7, threshold: 0.6))
    }

    func testUnsetSettingUsesDefaultThreshold() throws {
        let defaults = try makeDefaults()
        XCTAssertEqual(HotkeyService.holdThreshold(in: defaults), 0.35)
    }

    func testSavedSettingIsReadAndKeptInsideSliderRange() throws {
        let defaults = try makeDefaults()
        defaults.set(0.6, forKey: UserDefaultsKeys.hotkeyHoldThreshold)
        XCTAssertEqual(HotkeyService.holdThreshold(in: defaults), 0.6)
        defaults.set(5.0, forKey: UserDefaultsKeys.hotkeyHoldThreshold)
        XCTAssertEqual(HotkeyService.holdThreshold(in: defaults), 1.0)
        defaults.set(0.01, forKey: UserDefaultsKeys.hotkeyHoldThreshold)
        XCTAssertEqual(HotkeyService.holdThreshold(in: defaults), 0.15)
        defaults.set(Double.nan, forKey: UserDefaultsKeys.hotkeyHoldThreshold)
        XCTAssertEqual(HotkeyService.holdThreshold(in: defaults), 0.35)
    }

    func testSliderValueUsesTheSameValidationAsTheService() {
        XCTAssertEqual(HotkeyService.validHoldThreshold(0.6), 0.6)
        XCTAssertEqual(HotkeyService.validHoldThreshold(5.0), 1.0)
        XCTAssertEqual(HotkeyService.validHoldThreshold(0.01), 0.15)
        XCTAssertEqual(HotkeyService.validHoldThreshold(.nan), 0.35)
        XCTAssertEqual(HotkeyService.validHoldThreshold(.infinity), 0.35)
        XCTAssertEqual(HotkeyService.validHoldThreshold(nil), 0.35)
    }

    @MainActor
    func testSettingChangedDuringAPressAppliesOnlyFromTheNextPress() async throws {
        let defaults = try makeDefaults()
        defaults.set(0.35, forKey: UserDefaultsKeys.hotkeyHoldThreshold)
        let service = try makeFnHybridService(defaults: defaults)
        var stopCount = 0
        service.onDictationStop = { stopCount += 1 }

        // 按下时阈值为 0.35 秒；按住期间改为 1.0 秒，按住 0.7 秒松开仍按 0.35 秒判断为按住，结束录音。
        XCTAssertTrue(service.processEventForTesting(try makeFlagsChangedEvent(keyCode: 0x3F, flags: .function), source: .monitor))
        defaults.set(1.0, forKey: UserDefaultsKeys.hotkeyHoldThreshold)
        try await Task.sleep(for: .milliseconds(700))
        XCTAssertTrue(service.processEventForTesting(try makeFlagsChangedEvent(keyCode: 0x3F, flags: []), source: .monitor))
        XCTAssertEqual(stopCount, 1)
        XCTAssertNil(service.currentMode)

        // 下一次按键使用 1.0 秒，按住 0.7 秒松开算轻按，继续录音。
        try await Task.sleep(for: .milliseconds(200))
        try await press(service, holdingFor: .milliseconds(700))
        XCTAssertEqual(stopCount, 1)
        XCTAssertEqual(service.currentMode, .toggle)
    }

    @MainActor
    func testControlHoldKeepsTheSettingReadAtKeyDown() async throws {
        let defaults = try makeDefaults()
        defaults.set(0.4, forKey: UserDefaultsKeys.hotkeyHoldThreshold)
        let service = HotkeyService()
        service.suspendMonitoring()
        service.holdThresholdDefaults = defaults
        service.setHotkeyForTesting(UnifiedHotkey(keyCode: 0x3B, modifierFlags: 0, isFn: false), for: .hybrid)
        service.modifierFlagsStateProvider = { .control }

        var startDate: Date?
        var stopCount = 0
        let started = expectation(description: "Control hold starts recording")
        service.onDictationStart = { _ in
            startDate = Date()
            started.fulfill()
        }
        service.onDictationStop = { stopCount += 1 }

        let pressDate = Date()
        XCTAssertFalse(service.processEventForTesting(try makeFlagsChangedEvent(keyCode: 0x3B, flags: .control), source: .monitor))
        defaults.set(1.0, forKey: UserDefaultsKeys.hotkeyHoldThreshold)

        // 延迟开始仍按按下时的 0.4 秒。
        await fulfillment(of: [started], timeout: 2.0)
        let elapsed = try XCTUnwrap(startDate).timeIntervalSince(pressDate)
        XCTAssertGreaterThanOrEqual(elapsed, 0.4)
        XCTAssertLessThan(elapsed, 0.9)

        // 开始后按住 0.6 秒松开：按 0.4 秒判断为按住，结束录音。
        try await Task.sleep(for: .milliseconds(600))
        service.modifierFlagsStateProvider = { [] }
        _ = service.processEventForTesting(try makeFlagsChangedEvent(keyCode: 0x3B, flags: []), source: .monitor)
        XCTAssertEqual(stopCount, 1)
        XCTAssertNil(service.currentMode)
    }

    @MainActor
    func testSixTenthsSettingHalfSecondReleaseKeepsRecording() async throws {
        let service = try makeFnHybridService(threshold: 0.6)
        var stopCount = 0
        service.onDictationStop = { stopCount += 1 }

        try await press(service, holdingFor: .milliseconds(500))

        XCTAssertEqual(stopCount, 0)
        XCTAssertEqual(service.currentMode, .toggle)
    }

    @MainActor
    func testSixTenthsSettingSevenTenthsReleaseStopsRecording() async throws {
        let service = try makeFnHybridService(threshold: 0.6)
        var stopCount = 0
        service.onDictationStop = { stopCount += 1 }

        try await press(service, holdingFor: .milliseconds(700))

        XCTAssertEqual(stopCount, 1)
        XCTAssertNil(service.currentMode)
    }

    @MainActor
    func testChangedSettingAppliesToTheNextPress() async throws {
        let defaults = try makeDefaults()
        let service = try makeFnHybridService(defaults: defaults)
        var stopCount = 0
        service.onDictationStop = { stopCount += 1 }

        try await press(service, holdingFor: .milliseconds(500))
        XCTAssertEqual(stopCount, 1)
        XCTAssertNil(service.currentMode)

        defaults.set(0.6, forKey: UserDefaultsKeys.hotkeyHoldThreshold)
        try await Task.sleep(for: .milliseconds(200))
        try await press(service, holdingFor: .milliseconds(500))
        XCTAssertEqual(stopCount, 1)
        XCTAssertEqual(service.currentMode, .toggle)
    }

    @MainActor
    func testControlHoldStartsRecordingOnlyAfterTheSetting() async throws {
        let defaults = try makeDefaults()
        defaults.set(0.4, forKey: UserDefaultsKeys.hotkeyHoldThreshold)
        let service = HotkeyService()
        service.suspendMonitoring()
        service.holdThresholdDefaults = defaults
        service.setHotkeyForTesting(UnifiedHotkey(keyCode: 0x3B, modifierFlags: 0, isFn: false), for: .hybrid)
        service.modifierFlagsStateProvider = { .control }

        var startDate: Date?
        let started = expectation(description: "Control hold starts recording")
        service.onDictationStart = { _ in
            startDate = Date()
            started.fulfill()
        }

        let pressDate = Date()
        XCTAssertFalse(service.processEventForTesting(try makeFlagsChangedEvent(keyCode: 0x3B, flags: .control), source: .monitor))
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertNil(startDate)

        await fulfillment(of: [started], timeout: 2.0)
        let elapsed = try XCTUnwrap(startDate).timeIntervalSince(pressDate)
        XCTAssertGreaterThanOrEqual(elapsed, 0.4)
        XCTAssertEqual(service.currentMode, .pushToTalk)
    }

    private func makeDefaults() throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: "HybridHotkeyTimingTests.\(UUID().uuidString)"))
    }

    @MainActor
    private func makeFnHybridService(threshold: TimeInterval) throws -> HotkeyService {
        let defaults = try makeDefaults()
        defaults.set(threshold, forKey: UserDefaultsKeys.hotkeyHoldThreshold)
        return try makeFnHybridService(defaults: defaults)
    }

    @MainActor
    private func makeFnHybridService(defaults: UserDefaults) throws -> HotkeyService {
        let service = HotkeyService()
        service.suspendMonitoring()
        service.holdThresholdDefaults = defaults
        service.setHotkeyForTesting(UnifiedHotkey(keyCode: 0x00, modifierFlags: 0, isFn: true), for: .hybrid)
        return service
    }

    @MainActor
    private func press(_ service: HotkeyService, holdingFor duration: Duration) async throws {
        XCTAssertTrue(service.processEventForTesting(try makeFlagsChangedEvent(keyCode: 0x3F, flags: .function), source: .monitor))
        XCTAssertEqual(service.currentMode, .pushToTalk)
        try await Task.sleep(for: duration)
        XCTAssertTrue(service.processEventForTesting(try makeFlagsChangedEvent(keyCode: 0x3F, flags: []), source: .monitor))
    }

    private func makeFlagsChangedEvent(keyCode: UInt16, flags: NSEvent.ModifierFlags) throws -> NSEvent {
        try XCTUnwrap(
            NSEvent.keyEvent(
                with: .flagsChanged,
                location: .zero,
                modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: 0,
                context: nil,
                characters: "",
                charactersIgnoringModifiers: "",
                isARepeat: false,
                keyCode: keyCode
            )
        )
    }
}

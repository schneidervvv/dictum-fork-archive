import XCTest
@testable import TypeWhisper

final class SilenceAlertTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testAlertStartsWhenTheDelayHasPassedSinceTheInputWasReady() {
        var watch = SilenceAlertWatch()
        XCTAssertFalse(watch.update(now: start, delay: 5, inputReady: false, peakLevel: 0))
        // 输入在 2 秒后才就绪，计时从就绪开始。
        let ready = start.addingTimeInterval(2)
        XCTAssertFalse(watch.update(now: ready, delay: 5, inputReady: true, peakLevel: 0))
        XCTAssertFalse(watch.update(now: ready.addingTimeInterval(4.9), delay: 5, inputReady: true, peakLevel: 0))
        XCTAssertFalse(watch.isAlerting)
        XCTAssertTrue(watch.update(now: ready.addingTimeInterval(5), delay: 5, inputReady: true, peakLevel: 0))
        XCTAssertTrue(watch.isAlerting)
        XCTAssertFalse(watch.update(now: ready.addingTimeInterval(6), delay: 5, inputReady: true, peakLevel: 0))
        XCTAssertTrue(watch.isAlerting)
    }

    func testSoundEndsTheAlertAndItIsReportedOnlyOnce() {
        var watch = SilenceAlertWatch()
        _ = watch.update(now: start, delay: 2, inputReady: true, peakLevel: 0)
        XCTAssertTrue(watch.update(now: start.addingTimeInterval(2), delay: 2, inputReady: true, peakLevel: 0))
        XCTAssertFalse(watch.update(now: start.addingTimeInterval(2.1), delay: 2, inputReady: true, peakLevel: 0.0003))
        XCTAssertFalse(watch.isAlerting)
        XCTAssertFalse(watch.update(now: start.addingTimeInterval(30), delay: 2, inputReady: true, peakLevel: 0.0003))
        XCTAssertFalse(watch.isAlerting)
    }

    func testQuietRoomNoiseFloorNeverAlerts() {
        var watch = SilenceAlertWatch()
        _ = watch.update(now: start, delay: 2, inputReady: true, peakLevel: 0.0001)
        XCTAssertFalse(watch.update(now: start.addingTimeInterval(15), delay: 2, inputReady: true, peakLevel: 0.0001))
        XCTAssertFalse(watch.isAlerting)
    }

    func testTurningTheAlertOffHidesItAndTurningItBackOnDoesNotReportAgain() {
        var watch = SilenceAlertWatch()
        _ = watch.update(now: start, delay: nil, inputReady: true, peakLevel: 0)
        XCTAssertFalse(watch.update(now: start.addingTimeInterval(20), delay: nil, inputReady: true, peakLevel: 0))
        XCTAssertFalse(watch.isAlerting)
        XCTAssertTrue(watch.update(now: start.addingTimeInterval(20), delay: 5, inputReady: true, peakLevel: 0))
        XCTAssertFalse(watch.update(now: start.addingTimeInterval(21), delay: nil, inputReady: true, peakLevel: 0))
        XCTAssertFalse(watch.isAlerting)
        XCTAssertFalse(watch.update(now: start.addingTimeInterval(22), delay: 5, inputReady: true, peakLevel: 0))
        XCTAssertTrue(watch.isAlerting)
    }

    func testMessageNamesTheSecondsInBothLanguages() {
        XCTAssertEqual(
            String(localized: LocalizedStringResource("No sound in \(7) s. Check your microphone.", table: "DictumHome", locale: Locale(identifier: "zh-Hans"))),
            "7 秒内没有听到声音，请检查麦克风")
        XCTAssertEqual(
            String(localized: LocalizedStringResource("No sound in \(7) s. Check your microphone.", table: "DictumHome", locale: Locale(identifier: "en"))),
            "No sound in 7 s. Check your microphone.")
        XCTAssertEqual(
            String(localized: LocalizedStringResource("\(7) s", table: "DictumShell", locale: Locale(identifier: "zh-Hans"))),
            "7 秒")
    }
}

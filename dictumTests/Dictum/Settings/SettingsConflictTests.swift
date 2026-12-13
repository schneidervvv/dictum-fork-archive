import XCTest
@testable import TypeWhisper

/// 通用页「显示方式」（SETTINGS_MERGE C3）：一个选项写三个键，已保存的值显示出来的样子不变。
final class AppVisibilityTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite = ""

    override func setUp() {
        super.setUp()
        suite = "dictum-app-visibility-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    /// 屏幕上看到的结果：菜单栏图标，没有窗口时的 Dock 图标，有窗口时的 Dock 图标。
    /// 菜单栏图标显示时只看 `dictumShowInDock`（AppDelegate.shouldShowDockIcon），隐藏时按 DockIconVisibility 决定。
    private func visibleResult() -> [Bool] {
        let menuBar = defaults.object(forKey: UserDefaultsKeys.showMenuBarIcon) as? Bool ?? true
        let dock = defaults.object(forKey: UserDefaultsKeys.dictumShowInDock) as? Bool ?? true
        let behavior = DockIconBehavior(rawValue: defaults.string(forKey: UserDefaultsKeys.dockIconBehaviorWhenMenuBarHidden) ?? "") ?? .keepVisible
        func dockShown(windowOpen: Bool) -> Bool {
            menuBar ? dock : DockIconVisibility.shouldShowDockIcon(showMenuBarIcon: false, dockIconBehavior: behavior, hasVisibleManagedWindow: windowOpen)
        }
        return [menuBar, dockShown(windowOpen: false), dockShown(windowOpen: true)]
    }

    func testEveryStoredCombinationKeepsItsVisibleResultWhenSavedAgain() {
        let behaviors: [String?] = [nil, DockIconBehavior.keepVisible.rawValue, DockIconBehavior.onlyWhileWindowOpen.rawValue]
        for menuBar in [nil, true, false] as [Bool?] {
            for dock in [nil, true, false] as [Bool?] {
                for behavior in behaviors {
                    defaults.removePersistentDomain(forName: suite)
                    if let menuBar { defaults.set(menuBar, forKey: UserDefaultsKeys.showMenuBarIcon) }
                    if let dock { defaults.set(dock, forKey: UserDefaultsKeys.dictumShowInDock) }
                    if let behavior { defaults.set(behavior, forKey: UserDefaultsKeys.dockIconBehaviorWhenMenuBarHidden) }
                    let before = visibleResult()
                    let option = AppVisibility(defaults: defaults)

                    option.save(to: defaults)

                    let context = "menuBar=\(String(describing: menuBar)) dock=\(String(describing: dock)) behavior=\(String(describing: behavior))"
                    XCTAssertEqual(visibleResult(), before, context)
                    XCTAssertEqual(AppVisibility(defaults: defaults), option, context)
                }
            }
        }
    }

    func testNeverChangedSettingsShowMenuBarAndDock() {
        XCTAssertEqual(AppVisibility(defaults: defaults), .menuBarAndDock)
    }

    func testEachOptionGivesADifferentVisibleResult() {
        var results: [[Bool]: AppVisibility] = [:]
        for option in AppVisibility.allCases {
            option.save(to: defaults)
            XCTAssertNil(results.updateValue(option, forKey: visibleResult()), "\(option)")
            XCTAssertEqual(AppVisibility(defaults: defaults), option)
        }
        XCTAssertEqual(results[[true, true, true]], .menuBarAndDock)
        XCTAssertEqual(results[[true, false, false]], .menuBar)
        XCTAssertEqual(results[[false, true, true]], .dock)
        XCTAssertEqual(results[[false, false, true]], .dockWhileWindowOpen)
    }
}

/// 快捷键页「听写」一行编辑哪个槽：只设了仅按住说话时两个槽都空，按住快捷键仍显示发布时的默认值按住说话。
final class DictationShortcutSlotTests: XCTestCase {
    private let fn = UnifiedHotkey(keyCode: 0, modifierFlags: 0, isFn: true)

    func testBothSlotsEmptyUsesHoldToTalk() {
        XCTAssertEqual(DictationShortcutsSection.primarySlot(hybrid: [], toggle: []), .hybrid)
    }

    func testShortcutOnlyInToggleSlotKeepsHoldOff() {
        XCTAssertEqual(DictationShortcutsSection.primarySlot(hybrid: [], toggle: [fn]), .toggle)
    }

    func testShortcutInHybridSlotUsesHoldToTalk() {
        XCTAssertEqual(DictationShortcutsSection.primarySlot(hybrid: [fn], toggle: [fn]), .hybrid)
    }
}

/// 快捷键页「取消」（C4）和语音条页「说话时显示文字」（C1）改的是正在运行的听写模型。
@MainActor
final class SettingsRowSessionTests: DictationSessionTestCase {
    private var savedValues: [String: Any] = [:]
    private let keys = [UserDefaultsKeys.cancellationBehavior, UserDefaultsKeys.indicatorTranscriptPreviewEnabled]

    override func setUp() async throws {
        try await super.setUp()
        savedValues = Dictionary(uniqueKeysWithValues: keys.compactMap { key in UserDefaults.standard.object(forKey: key).map { (key, $0) } })
    }

    override func tearDown() async throws {
        for key in keys {
            if let value = savedValues[key] { UserDefaults.standard.set(value, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
        }
        try await super.tearDown()
    }

    func testCancelRowDecidesWhetherEscCancelsTheRecording() async throws {
        let fixture = try makeFixture()
        let session = await fixture.startFromAPI(mode: .dictation)
        XCTAssertEqual(fixture.model.state, .recording)
        let selection = CancelShortcutRow(dictation: fixture.model).$dictation.cancellationBehavior

        selection.wrappedValue = .disabled
        XCTAssertFalse(fixture.hotkeys.isCancellationAvailable, "关闭后 Esc 交给前台应用，不取消录音")
        XCTAssertEqual(UserDefaults.standard.string(forKey: UserDefaultsKeys.cancellationBehavior), "disabled")

        selection.wrappedValue = .doubleEscape
        XCTAssertTrue(fixture.hotkeys.isCancellationAvailable)
        XCTAssertEqual(UserDefaults.standard.string(forKey: UserDefaultsKeys.cancellationBehavior), "doubleEscape")
        XCTAssertEqual(DictationViewModel.loadCancellationBehavior(), .doubleEscape)

        _ = fixture.model.apiStopRecording()
        _ = try await fixture.waitUntilCompleted(session)
    }

    func testShowTextWhileSpeakingReachesTheRunningModelWithoutRelaunch() throws {
        UserDefaults.standard.set(true, forKey: UserDefaultsKeys.indicatorTranscriptPreviewEnabled)
        let fixture = try makeFixture()
        XCTAssertTrue(fixture.model.indicatorTranscriptPreviewEnabled)

        ShowTextWhileSpeakingRow(dictation: fixture.model).$dictation.indicatorTranscriptPreviewEnabled.wrappedValue = false

        XCTAssertFalse(fixture.model.indicatorTranscriptPreviewEnabled, "下一次听写读取的是运行中模型的值")
        XCTAssertFalse(DictationViewModel.loadIndicatorTranscriptPreviewEnabled(), "重新启动后仍是关闭")
    }
}

import AppKit
import SwiftUI
import XCTest
@testable import TypeWhisper

/// 开着语音条时，屏幕上不会同时出现旧指示器：「可见性」设为始终显示，空闲时也不显示。
@MainActor
final class VoiceBarLegacyIndicatorTests: XCTestCase {
    private var vm: DictationViewModel { .shared }
    private var savedVoiceBar: Any?
    private var savedStyle: IndicatorStyle = .notch
    private var savedVisibility: NotchIndicatorVisibility = .duringActivity

    override func setUp() async throws {
        try await super.setUp()
        savedVoiceBar = UserDefaults.standard.object(forKey: VoiceBarPresentation.enabledKey)
        savedStyle = vm.indicatorStyle
        savedVisibility = vm.notchIndicatorVisibility
    }

    override func tearDown() async throws {
        if let savedVoiceBar {
            UserDefaults.standard.set(savedVoiceBar, forKey: VoiceBarPresentation.enabledKey)
        } else {
            UserDefaults.standard.removeObject(forKey: VoiceBarPresentation.enabledKey)
        }
        vm.indicatorStyle = savedStyle
        vm.notchIndicatorVisibility = savedVisibility
        try await super.tearDown()
    }

    func testAlwaysVisibleLegacyIndicatorStaysHiddenAtIdleWhileVoiceBarIsOn() async throws {
        guard let screen = NSScreen.screens.first else {
            throw XCTSkip("Indicator panel tests require an available screen")
        }
        XCTAssertEqual(vm.state, .idle)
        XCTAssertFalse(IndicatorPreviewSession.shared.isActive)
        let resolver = IndicatorScreenResolver(
            focusedElementPositionProvider: { nil },
            focusedWindowFrameProvider: { nil },
            frontmostApplicationProvider: { nil },
            mouseLocationProvider: { CGPoint(x: screen.frame.midX, y: screen.frame.midY) },
            screensProvider: { [screen] },
            mainScreenProvider: { screen },
            windowFrameProvider: { _ in nil }
        )
        let notch = NotchIndicatorPanel(screenResolver: resolver, displayModeProvider: { .activeScreen }, content: { _ in Color.black })
        let overlay = OverlayIndicatorPanel(screenResolver: resolver, displayModeProvider: { .activeScreen },
                                            overlayPositionProvider: { .top }, content: { Color.black })
        let minimal = MinimalIndicatorPanel(screenResolver: resolver, displayModeProvider: { .activeScreen },
                                            overlayPositionProvider: { .top }, content: { Color.black })
        let panels: [(IndicatorStyle, NSPanel, () -> Void)] = [
            (.notch, notch, { notch.updateVisibility(vm: self.vm) }),
            (.overlay, overlay, { overlay.updateVisibility(vm: self.vm) }),
            (.minimal, minimal, { minimal.updateVisibility(vm: self.vm) }),
        ]
        defer {
            notch.dismiss()
            overlay.dismiss()
            minimal.dismiss()
        }

        for (style, panel, updateVisibility) in panels {
            UserDefaults.standard.set(true, forKey: VoiceBarPresentation.enabledKey)
            vm.indicatorStyle = style
            vm.notchIndicatorVisibility = .always

            updateVisibility()
            XCTAssertFalse(panel.isVisible, "\(style)：开着语音条时旧指示器不显示")

            // 对照：关掉语音条后，同样的设置会让旧指示器在空闲时显示。
            UserDefaults.standard.set(false, forKey: VoiceBarPresentation.enabledKey)
            updateVisibility()
            XCTAssertTrue(panel.isVisible, "\(style)：关掉语音条后旧指示器按「始终显示」出现")

            UserDefaults.standard.set(true, forKey: VoiceBarPresentation.enabledKey)
            updateVisibility()
            let isHidden = await hidden(panel)
            XCTAssertTrue(isHidden, "\(style)：重新打开语音条后旧指示器消失")
        }
    }

    /// 刘海指示器收起时有一小段动画，动画结束后才从屏幕上移除。
    private func hidden(_ panel: NSPanel) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(2)
        while panel.isVisible, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        return !panel.isVisible
    }
}

import AppKit
import ApplicationServices
import SwiftUI
import XCTest
@testable import TypeWhisper

@MainActor
final class AIModelsProviderRowTests: XCTestCase {
    /// 走 VoiceOver 用的辅助功能接口按下供应商行，行必须被选中。
    func testVoiceOverPressSelectsProviderRow() throws {
        var selectedCount = 0
        let row = AIModelsProviderRow(
            position: 2, providerID: "openrouter", name: "OpenRouter",
            modelID: "google/gemma-4-26b-a4b-it:free", status: DictumTheme.success,
            isSelected: false, isHovered: false
        ) { selectedCount += 1 }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 276, height: 50),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: row.frame(width: 276))
        // SwiftUI 只为屏幕上的窗口生成辅助功能元素；透明窗口不会挡住屏幕上的其他内容。
        window.alphaValue = 0
        window.orderFrontRegardless()
        defer { window.close() }
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        let app = AXUIElementCreateApplication(getpid())
        let windows = Self.attribute(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
        let button = try XCTUnwrap(windows.lazy.compactMap { Self.find(in: $0) { element in
            let description = Self.attribute(element, kAXDescriptionAttribute) as? String ?? ""
            return Self.attribute(element, kAXRoleAttribute) as? String == kAXButtonRole
                && description.contains("OpenRouter") && description.contains("google/gemma-4-26b-a4b-it:free")
        } }.first, "供应商行应作为一个带名称和模型的按钮出现")

        XCTAssertEqual(AXUIElementPerformAction(button, kAXPressAction as CFString), .success)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(selectedCount, 1)
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    private static func find(in element: AXUIElement, where matches: (AXUIElement) -> Bool) -> AXUIElement? {
        if matches(element) { return element }
        for child in attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
            if let found = find(in: child, where: matches) { return found }
        }
        return nil
    }
}

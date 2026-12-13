import Foundation

/// 通用页的「显示方式」：一个选项同时写入菜单栏图标和 Dock 图标的三个键。
/// 菜单栏图标显示时，Dock 图标看 `dictumShowInDock`；菜单栏图标隐藏时，Dock 图标看 `dockIconBehaviorWhenMenuBarHidden`。
enum AppVisibility: String, CaseIterable, Identifiable {
    case menuBarAndDock
    case menuBar
    case dock
    case dockWhileWindowOpen

    var id: String { rawValue }

    /// 已保存的三个键在现在的应用里看到的样子。
    init(defaults: UserDefaults) {
        self.init(
            showsMenuBarIcon: defaults.object(forKey: UserDefaultsKeys.showMenuBarIcon) as? Bool ?? true,
            showsInDock: defaults.object(forKey: UserDefaultsKeys.dictumShowInDock) as? Bool ?? true,
            dockIconBehavior: defaults.string(forKey: UserDefaultsKeys.dockIconBehaviorWhenMenuBarHidden)
        )
    }

    init(showsMenuBarIcon: Bool, showsInDock: Bool, dockIconBehavior: String?) {
        if showsMenuBarIcon {
            self = showsInDock ? .menuBarAndDock : .menuBar
        } else {
            let behavior = dockIconBehavior.flatMap(DockIconBehavior.init(rawValue:)) ?? .keepVisible
            self = behavior == .keepVisible ? .dock : .dockWhileWindowOpen
        }
    }

    var showsMenuBarIcon: Bool { self == .menuBarAndDock || self == .menuBar }

    func save(to defaults: UserDefaults) {
        defaults.set(showsMenuBarIcon, forKey: UserDefaultsKeys.showMenuBarIcon)
        defaults.set(self == .menuBarAndDock || self == .dock, forKey: UserDefaultsKeys.dictumShowInDock)
        defaults.set((self == .dockWhileWindowOpen ? DockIconBehavior.onlyWhileWindowOpen : .keepVisible).rawValue,
                     forKey: UserDefaultsKeys.dockIconBehaviorWhenMenuBarHidden)
    }

    var titleKey: String {
        switch self {
        case .menuBarAndDock: "Menu bar and Dock"
        case .menuBar: "Menu bar only"
        case .dock: "Dock only"
        case .dockWhileWindowOpen: "Dock while a window is open"
        }
    }
}

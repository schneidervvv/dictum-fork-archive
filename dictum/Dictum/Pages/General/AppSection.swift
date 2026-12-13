import SwiftUI

struct AppSection: View {
    @ObservedObject private var launchAtLogin = ServiceContainer.shared.launchAtLoginController
    @AppStorage(UserDefaultsKeys.showMenuBarIcon) private var showMenuBarIcon = true
    @AppStorage(UserDefaultsKeys.dictumShowInDock) private var showInDock = true
    @AppStorage(UserDefaultsKeys.dockIconBehaviorWhenMenuBarHidden) private var dockIconBehavior = DockIconBehavior.keepVisible.rawValue
    @State private var language = UserDefaults.standard.string(forKey: UserDefaultsKeys.preferredAppLanguage) ?? "system"
    @State private var needsRestart = false

    private var languageLabel: String {
        ["zh-Hans": "简体中文", "en": "English", "de": "Deutsch", "ja": "日本語"][language]
            ?? String(localized: "System", table: "DictumShell")
    }

    var body: some View {
        GroupedFormSection(title: "App", tableName: "DictumShell") {
            GroupedFormToggle(title: "Launch at login", isOn: Binding(
                    get: { launchAtLogin.isEnabled || launchAtLogin.requiresApproval },
                    set: { launchAtLogin.setUserChoice($0) }
                ), separated: false)
            if let error = launchAtLogin.lastErrorDescription {
                Text(error).font(DictumTheme.Typography.secondary).foregroundStyle(DictumTheme.danger).padding(10)
            }
            GroupedFormRow(separated: true) {
                Text("Show dictum in", tableName: "DictumSettings")
                Spacer()
                let visibility = AppVisibility(showsMenuBarIcon: showMenuBarIcon, showsInDock: showInDock, dockIconBehavior: dockIconBehavior)
                DictumPopup(title: "Show dictum in", selection: Binding(get: { visibility }, set: { $0.save(to: .standard) }),
                            tableName: "DictumSettings",
                            value: Text(LocalizedStringKey(visibility.titleKey), tableName: "DictumSettings")) {
                    ForEach(AppVisibility.allCases) { option in
                        Text(LocalizedStringKey(option.titleKey), tableName: "DictumSettings").tag(option)
                    }
                }
            }
            GroupedFormRow(separated: true) {
                Text("Language", tableName: "DictumShell")
                Spacer()
                DictumPopup(title: "Language", selection: $language, value: Text(verbatim: languageLabel)) {
                    Text("System", tableName: "DictumShell").tag("system")
                    Text(verbatim: "简体中文").tag("zh-Hans")
                    Text(verbatim: "English").tag("en")
                    // dictum 自己的界面没有德文和日文，选了也只翻译旧界面；按 SETTINGS_MERGE 规则 4 保留，由负责人以后决定。
                    Text(verbatim: "Deutsch").tag("de")
                    Text(verbatim: "日本語").tag("ja")
                }
            }
            GroupedFormRow(separated: true) {
                Text("Advanced settings", tableName: "DictumShell")
                Spacer()
                Button { ManagedAppWindowOpener.shared.open(id: "settings") } label: {
                    HStack(spacing: 6) {
                        Text("Open", tableName: "DictumShell")
                        Image(systemName: "arrow.up.right").accessibilityHidden(true)
                    }
                }.buttonStyle(DictumControlStyle(kind: .smallButton))
            }
        }
        .onAppear { launchAtLogin.refreshStatus() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            launchAtLogin.refreshStatus()
        }
        .onChange(of: language) { _, value in
            if value == "system" {
                UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.preferredAppLanguage)
                UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            } else {
                UserDefaults.standard.set(value, forKey: UserDefaultsKeys.preferredAppLanguage)
                UserDefaults.standard.set([value], forKey: "AppleLanguages")
            }
            needsRestart = true
        }
        .alert(Text("Restart required", tableName: "DictumShell"), isPresented: $needsRestart) {
            Button { ApplicationRelauncher.relaunch() } label: { Text("Restart now", tableName: "DictumShell") }
            Button(role: .cancel) {} label: { Text("Later", tableName: "DictumShell") }
        } message: {
            Text("The language change will take effect after restarting dictum.", tableName: "DictumShell")
        }
    }
}

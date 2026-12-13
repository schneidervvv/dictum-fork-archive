import SwiftUI

struct AboutSection: View {
    private var version: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        GroupedFormSection(title: "About", tableName: "DictumSettings") {
            GroupedFormRow {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().scaledToFit().frame(width: 32, height: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "dictum").fontWeight(.medium)
                    Text("Version \(version)", tableName: "DictumSettings")
                        .font(.caption).foregroundStyle(DictumTheme.textSecondary)
                }
                Spacer()
            }
            .padding(.vertical, 6)
            GroupedFormRow(separated: true) {
                Text("Setup wizard", tableName: "DictumSettings")
                Spacer()
                Button {
                    UserDefaults.standard.set(0, forKey: UserDefaultsKeys.setupWizardCurrentStep)
                    NotificationCenter.default.post(name: .resetSetupWizardWindow, object: nil)
                    ManagedAppWindowOpener.shared.open(id: "setup")
                } label: { Text("Open", tableName: "DictumShell") }
                    .buttonStyle(DictumControlStyle(kind: .smallButton))
            }
            GroupedFormRow(separated: true) {
                VStack(alignment: .leading, spacing: 3) {
                    Link(destination: URL(string: "https://github.com/TypeWhisper/typewhisper-mac")!) {
                        Text("Based on TypeWhisper", tableName: "DictumSettings")
                    }
                    Text(verbatim: "© 2024-2026 TypeWhisper Contributors · GNU GPL v3.0")
                        .font(.caption).foregroundStyle(DictumTheme.textSecondary)
                }
                .padding(.vertical, 6)
                Spacer()
            }
        }
    }
}

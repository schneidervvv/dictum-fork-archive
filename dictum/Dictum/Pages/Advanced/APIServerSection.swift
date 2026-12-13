import SwiftUI

/// 本机 API 服务器：开关、令牌和运行状态；开启后列出可以直接复制的调用示例。
struct APIServerSection: View {
    @ObservedObject private var server = APIServerViewModel.shared
    @StateObject private var copied = ActionConfirmation(duration: .seconds(2))
    @State private var cliInstalled = CommandLineTool.isInstalled

    var body: some View {
        GroupedFormSection(title: "API server", tableName: "DictumSettings") {
            GroupedFormRow {
                VStack(alignment: .leading, spacing: 3) {
                    Text("API server", tableName: "DictumSettings")
                    if server.isEnabled {
                        Text(server.isRunning ? "Running on 127.0.0.1:\(String(server.port))" : "Not running", tableName: "DictumSettings")
                            .font(.caption).foregroundStyle(server.isRunning ? DictumTheme.textSecondary : DictumTheme.warning)
                    }
                }
                Spacer()
                Toggle(isOn: $server.isEnabled) { Text("API server", tableName: "DictumSettings") }
                    .labelsHidden().toggleStyle(.switch).controlSize(.mini)
            }
            .onChange(of: server.isEnabled) { _, enabled in
                if enabled { server.startServer() } else { server.stopServer() }
            }
            if let error = server.errorMessage, server.isEnabled {
                Text(verbatim: error).font(DictumTheme.Typography.secondary).foregroundStyle(DictumTheme.danger).padding(10)
            }
            GroupedFormRow(separated: true) {
                Text("Require API token", tableName: "DictumSettings")
                Spacer()
                if server.isRunning, server.requiresAuthentication, let token = server.currentAPIToken {
                    if let message = copied.message(for: "token") { ActionConfirmationLabel(message: message) }
                    Button { copy(token, source: "token") } label: { Text("Copy token", tableName: "DictumSettings") }
                        .buttonStyle(DictumControlStyle(kind: .smallButton))
                }
                Toggle(isOn: $server.requiresAuthentication) { Text("Require API token", tableName: "DictumSettings") }
                    .labelsHidden().toggleStyle(.switch).controlSize(.mini)
            }
            if server.isEnabled, !server.requiresAuthentication {
                Text("Without a token, any app on this Mac can start dictation and read your history and settings.", tableName: "DictumSettings")
                    .font(DictumTheme.Typography.secondary).foregroundStyle(DictumTheme.warning).padding(10)
            }
            if server.isEnabled {
                ForEach(examples, id: \.command) { example in
                    GroupedFormRow(separated: true) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(example.title, tableName: "DictumSettings").font(DictumTheme.Typography.secondary).foregroundStyle(DictumTheme.textSecondary)
                            Text(verbatim: example.command).font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                        }
                        .padding(.vertical, 6)
                        Spacer()
                        if let message = copied.message(for: example.command) { ActionConfirmationLabel(message: message) }
                        Button { copy(example.command, source: example.command) } label: { Image(systemName: "doc.on.doc") }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(Text("Copy", tableName: "DictumHistory"))
                    }
                }
            }
        }
        .onAppear { cliInstalled = CommandLineTool.isInstalled }
    }

    private var examples: [(title: LocalizedStringKey, command: String)] {
        if cliInstalled {
            return [
                ("Check status", "typewhisper status"),
                ("Transcribe a file", "typewhisper transcribe audio.wav"),
                ("Transcribe as JSON", "typewhisper transcribe audio.wav --json"),
                ("List models", "typewhisper models"),
            ]
        }
        let auth = server.requiresAuthentication ? "-H \"Authorization: Bearer $TYPEWHISPER_API_TOKEN\" " : ""
        let discovery = AppConstants.appSupportDirectory.appendingPathComponent("api-discovery.json").path
        let base = "http://127.0.0.1:\(server.port)"
        return (server.requiresAuthentication
            ? [("Read the API token", "export TYPEWHISPER_API_TOKEN=\"$(jq -r .token \"\(discovery)\")\"")] : [])
            + [
                ("Check status", "curl \(base)/v1/status"),
                ("Transcribe a file", "curl -X POST \(base)/v1/transcribe \(auth)-F \"file=@audio.wav\""),
                ("List models", "curl \(auth)\(base)/v1/models"),
            ]
    }

    private func copy(_ string: String, source: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(string, forType: .string)
        copied.show(String(localized: "Copied", table: "DictumHistory"), source: source)
    }
}

/// 命令行工具 `/usr/local/bin/typewhisper` 是指向应用内 `typewhisper-cli` 的链接，安装和卸载要管理员权限。
enum CommandLineTool {
    static let symlinkPath = "/usr/local/bin/typewhisper"

    static var binaryPath: String {
        Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/typewhisper-cli").path
    }

    static var isInstalled: Bool {
        (try? FileManager.default.destinationOfSymbolicLink(atPath: symlinkPath)) == binaryPath
    }

    static func install(completion: @escaping @MainActor @Sendable () -> Void) {
        runWithAdministratorPrivileges("mkdir -p /usr/local/bin && ln -sf '\(binaryPath)' '\(symlinkPath)'", completion: completion)
    }

    static func uninstall(completion: @escaping @MainActor @Sendable () -> Void) {
        runWithAdministratorPrivileges("rm -f '\(symlinkPath)'", completion: completion)
    }

    private static func runWithAdministratorPrivileges(_ command: String, completion: @escaping @MainActor @Sendable () -> Void) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", "do shell script \"\(command)\" with administrator privileges"]
        process.terminationHandler = { _ in
            Task { @MainActor in completion() }
        }
        try? process.run()
    }
}

struct CommandLineToolSection: View {
    @State private var installed = CommandLineTool.isInstalled

    var body: some View {
        GroupedFormSection(title: "Command line tool", footer: "Uses the API server.", tableName: "DictumSettings") {
            GroupedFormRow {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: "typewhisper")
                    Text(installed ? "Installed at \(CommandLineTool.symlinkPath)" : "Not installed", tableName: "DictumSettings")
                        .font(.caption).foregroundStyle(DictumTheme.textSecondary)
                }
                Spacer()
                Button {
                    if installed { CommandLineTool.uninstall { installed = CommandLineTool.isInstalled } }
                    else { CommandLineTool.install { installed = CommandLineTool.isInstalled } }
                } label: {
                    installed ? Text("Uninstall", tableName: "DictumSettings") : Text("Install", tableName: "DictumSettings")
                }
                .buttonStyle(DictumControlStyle(kind: .smallButton))
            }
        }
        .onAppear { installed = CommandLineTool.isInstalled }
    }
}

struct IntegrationsSection: View {
    @AppStorage(UserDefaultsKeys.browserExtensionConnected) private var browserExtensionConnected = false
    @State private var raycastInstalled = false

    var body: some View {
        GroupedFormSection(title: "Integrations", footer: "Both use the API server.", tableName: "DictumSettings") {
            GroupedFormRow {
                Text(verbatim: "Raycast")
                Spacer()
                if raycastInstalled {
                    Button { NSWorkspace.shared.open(DictumRaycastExtension.openURL) } label: { Text("Open in Raycast", tableName: "DictumSettings") }
                        .buttonStyle(DictumControlStyle(kind: .smallButton))
                } else {
                    Button { NSWorkspace.shared.open(DictumRaycastExtension.repositoryURL) } label: {
                        HStack(spacing: 6) {
                            Text("Get the extension", tableName: "DictumSettings")
                            Image(systemName: "arrow.up.right").accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(DictumControlStyle(kind: .smallButton))
                }
            }
            GroupedFormRow(separated: true) {
                Text("Browser extension", tableName: "DictumSettings")
                Spacer()
                Text(browserExtensionConnected ? "Connected" : "Not connected", tableName: "DictumSettings")
                    .foregroundStyle(DictumTheme.textSecondary)
            }
        }
        .onAppear {
            raycastInstalled = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.raycast.macos") != nil
                && DictumRaycastExtension.isInstalled()
        }
    }
}

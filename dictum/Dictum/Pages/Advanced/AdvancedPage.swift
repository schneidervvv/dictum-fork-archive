import SwiftUI
import UniformTypeIdentifiers

struct AdvancedPage: View {
    @State private var cliInstalled = CommandLineTool.isInstalled

    var body: some View {
        DictumPageFrame(page: .advanced) {
            ScrollView {
                VStack(spacing: 22) {
                    DataSection()
                    APIServerSection(cliInstalled: cliInstalled)
                    CommandLineToolSection(installed: $cliInstalled)
                    IntegrationsSection()
                    AboutSection()
                }
                .frame(maxWidth: 600)
                .padding(.top, 4).padding(.horizontal, 28).padding(.bottom, 28)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.never)
        }
        .onAppear { cliInstalled = CommandLineTool.isInstalled }
    }
}

/// 设置的导入导出、诊断信息、全部数据的导出和删除、使用统计的清除。
private struct DataSection: View {
    @ObservedObject private var dictation = DictationViewModel.shared
    @ObservedObject private var errorLogService = ServiceContainer.shared.errorLogService
    @StateObject private var confirmation = ActionConfirmation(duration: .seconds(4))
    @State private var exportBackupDraft: ExportBackupDraft?
    @State private var showImportSheet = false
    @State private var isImportingBackup = false
    @State private var isExportingAllData = false
    @State private var isDeletingAllData = false
    @State private var confirmDeleteAllData = false
    @State private var confirmClearStatistics = false
    @State private var failure: String?
    @State private var importSummary: String?

    private var isBusy: Bool { isImportingBackup || isExportingAllData || isDeletingAllData }

    var body: some View {
        GroupedFormSection(title: "Data", tableName: "DictumSettings") {
            GroupedFormRow {
                Text("Settings", tableName: "DictumShell")
                Spacer()
                if isImportingBackup { ProgressView().controlSize(.small) }
                button("Export…") { beginExport() }.disabled(isBusy)
                button("Import…") { showImportSheet = true }.disabled(isBusy)
            }
            GroupedFormRow(separated: true) {
                Text("Diagnostics", tableName: "DictumSettings")
                Spacer()
                if let message = confirmation.message(for: "diagnostics") { ActionConfirmationLabel(message: message) }
                button("Export…") { exportDiagnostics() }
            }
            GroupedFormRow(separated: true) {
                Text("All data", tableName: "DictumSettings")
                Spacer()
                if isExportingAllData || isDeletingAllData { ProgressView().controlSize(.small) }
                button("Export…") { exportAllData() }.disabled(isBusy)
                Button(role: .destructive) { confirmDeleteAllData = true } label: { Text("Delete…", tableName: "DictumSettings") }
                    .buttonStyle(DictumControlStyle(kind: .smallButton)).foregroundStyle(DictumTheme.danger)
                    .disabled(isBusy)
            }
            GroupedFormRow(separated: true) {
                Text("Usage statistics", tableName: "DictumSettings")
                Spacer()
                Button(role: .destructive) { confirmClearStatistics = true } label: { Text("Clear…", tableName: "DictumSettings") }
                    .buttonStyle(DictumControlStyle(kind: .smallButton))
            }
        }
        .confirmationDialog(Text("Delete all data?", tableName: "DictumSettings"), isPresented: $confirmDeleteAllData) {
            Button(role: .destructive) { deleteAllData() } label: { Text("Delete All Data and Quit", tableName: "DictumSettings") }
        } message: {
            Text("dictum deletes its history, recordings, dictionary, snippets, workflows, settings, plugins, models and API keys on this Mac, then quits. Data in the sync folder and on other devices stays. This cannot be undone.", tableName: "DictumSettings")
        }
        .confirmationDialog(Text("Clear usage statistics?", tableName: "DictumSettings"), isPresented: $confirmClearStatistics) {
            Button(role: .destructive) { ServiceContainer.shared.usageStatisticsService.clearUsageStatistics() } label: {
                Text("Clear", tableName: "DictumSettings")
            }
        } message: {
            Text("Word counts, app usage and activity are deleted. History stays.", tableName: "DictumSettings")
        }
        .alert(Text("Something went wrong", tableName: "DictumSettings"), isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button(role: .cancel) {} label: { Text("OK", tableName: "DictumHistory") }
        } message: { Text(verbatim: failure ?? "") }
        .alert(Text("Import complete", tableName: "DictumSettings"), isPresented: Binding(get: { importSummary != nil }, set: { if !$0 { importSummary = nil } })) {
            Button(role: .cancel) {} label: { Text("OK", tableName: "DictumHistory") }
        } message: { Text(verbatim: importSummary ?? "") }
        .sheet(item: $exportBackupDraft) { draft in
            BackupExportSheet(backup: draft.backup) { categories in
                performBackupExport(draft.backup, categories: categories)
            }
        }
        .sheet(isPresented: $showImportSheet) {
            BackupImportSheet { backup, categories, mode in
                isImportingBackup = true
                Task {
                    await performBackupImport(backup, categories: categories, mode: mode)
                    isImportingBackup = false
                }
            }
        }
    }

    private func button(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title, tableName: "DictumSettings") }
            .buttonStyle(DictumControlStyle(kind: .smallButton))
    }

    private func exportDiagnostics() {
        let panel = NSSavePanel()
        panel.title = String(localized: "Export diagnostics", table: "DictumSettings")
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        let timestamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        panel.nameFieldStringValue = "typewhisper-diagnostics-\(timestamp).json"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                do {
                    try await errorLogService.exportDiagnostics(to: url)
                    confirmation.show(String(localized: "Saved \(url.lastPathComponent)", table: "DictumSettings"), source: "diagnostics")
                } catch {
                    failure = error.localizedDescription
                }
            }
        }
    }

    /// 先生成快照再打开选择分类的面板，面板一打开就能显示每个分类的数量。
    private func beginExport() {
        do {
            exportBackupDraft = ExportBackupDraft(backup: try Self.buildBackup())
        } catch {
            failure = error.localizedDescription
        }
    }

    private static func buildBackup() throws -> SettingsBackupExporter.SettingsBackup {
        let container = ServiceContainer.shared
        return try SettingsBackupExporter.buildBackup(
            workflowService: container.workflowService,
            dictionaryService: container.dictionaryService,
            snippetService: container.snippetService,
            profileService: container.profileService,
            promptActionService: container.promptActionService,
            pluginManager: container.pluginManager,
            historyService: container.historyService
        )
    }

    private func performBackupExport(_ backup: SettingsBackupExporter.SettingsBackup, categories: Set<SettingsBackupExporter.Category>) {
        guard let url = SettingsBackupExporter.presentSavePanel() else { return }
        do {
            try SettingsBackupExporter.saveToFile(SettingsBackupExporter.filtered(backup, to: categories), to: url)
        } catch {
            failure = error.localizedDescription
        }
    }

    private func performBackupImport(
        _ backup: SettingsBackupExporter.SettingsBackup,
        categories: Set<SettingsBackupExporter.Category>,
        mode: SettingsBackupExporter.ImportMode
    ) async {
        let container = ServiceContainer.shared
        let result = await SettingsBackupExporter.importBackup(
            SettingsBackupExporter.filtered(backup, to: categories),
            mode: mode,
            workflowService: container.workflowService,
            dictionaryService: container.dictionaryService,
            snippetService: container.snippetService,
            profileService: container.profileService,
            promptActionService: container.promptActionService,
            pluginManager: container.pluginManager,
            historyService: container.historyService,
            usageStatisticsService: container.usageStatisticsService,
            liveFieldTranscriptEnabledDidChange: { enabled in
                dictation.liveFieldTranscriptEnabled = enabled
            },
            cancellationBehaviorDidChange: { behavior in
                dictation.cancellationBehavior = behavior
            },
            indicatorThemeDidChange: { theme in
                dictation.indicatorTheme = theme
            },
            recoveryRetentionPolicyDidChange: { policy in
                _ = container.audioRecordingService.updateRecoveryRetentionPolicy(policy)
            },
            dictationRecoveryPreferencesDidChange: {
                DictationRecoveryViewModel.shared.reloadPreferencesFromDefaults()
            },
            hotkeysDidChange: {
                dictation.reloadHotkeysFromDefaults()
            },
            translationLanguagesDidChange: {
                TranslationLanguageStore.shared.reload()
            }
        )
        importSummary = Self.importSummary(result)
    }

    private static func importSummary(_ result: SettingsBackupExporter.ImportResult) -> String {
        func line(_ format: String.LocalizationValue, _ values: CVarArg...) -> String {
            String(format: String(localized: format, table: "DictumSettings"), arguments: values)
        }
        var lines = [
            line("Workflows: %lld imported, %lld updated, %lld skipped", Int64(result.workflowsImported), Int64(result.workflowsUpdated), Int64(result.workflowsSkipped)),
            line("Dictionary: %lld imported, %lld skipped", Int64(result.dictionaryImported), Int64(result.dictionarySkipped)),
            line("Snippets: %lld imported, %lld skipped", Int64(result.snippetsImported), Int64(result.snippetsSkipped)),
            line("Prompt actions: %lld imported, %lld updated, %lld skipped", Int64(result.promptActionsImported), Int64(result.promptActionsUpdated), Int64(result.promptActionsSkipped)),
            line("Profiles: %lld imported, %lld updated, %lld skipped", Int64(result.profilesImported), Int64(result.profilesUpdated), Int64(result.profilesSkipped)),
            line("Shortcuts: %lld applied, %lld skipped", Int64(result.hotkeysApplied), Int64(result.hotkeysSkipped)),
            line("Plugins: %lld configured, %lld unavailable", Int64(result.pluginsConfigured), Int64(result.pluginsSkipped)),
            line("History: %lld imported", Int64(result.historyImported)),
        ]
        if result.historySkippedByRetention > 0 {
            lines.append(line("History: %lld skipped, older than Keep history", Int64(result.historySkippedByRetention)))
        }
        if result.historySkippedUnreadableDestination > 0 {
            lines.append(line("History: %lld skipped, current history could not be read", Int64(result.historySkippedUnreadableDestination)))
        }
        if result.historySkippedAsDuplicate > 0 {
            lines.append(line("History: %lld skipped, already present", Int64(result.historySkippedAsDuplicate)))
        }
        if result.preferencesApplied > 0 {
            lines.append(line("Preferences: %lld applied", Int64(result.preferencesApplied)))
        }
        return lines.joined(separator: "\n")
    }

    private func exportAllData() {
        guard let url = UserDataExportService.presentSavePanel() else { return }
        let settingsBackup: Data
        do {
            settingsBackup = try SettingsBackupExporter.encodedJSON(Self.buildBackup())
        } catch {
            failure = error.localizedDescription
            return
        }
        isExportingAllData = true
        Task {
            defer { isExportingAllData = false }
            do {
                try await UserDataExportService.export(to: url, settingsBackup: settingsBackup)
                NSWorkspace.shared.activateFileViewerSelecting([url])
            } catch {
                failure = error.localizedDescription
            }
        }
    }

    private func deleteAllData() {
        isDeletingAllData = true
        Task {
            let failures = await UserDataEraser.prepareForErase(apiServer: APIServerViewModel.shared, container: ServiceContainer.shared)
            UserDataEraser.eraseAllAndQuit(earlierFailures: failures)
        }
    }
}

/// 生成好的设置快照，用 `.sheet(item:)` 打开导出面板，面板不会在没有内容时出现。
private struct ExportBackupDraft: Identifiable {
    let id = UUID()
    let backup: SettingsBackupExporter.SettingsBackup
}

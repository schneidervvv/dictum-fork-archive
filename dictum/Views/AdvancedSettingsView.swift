import SwiftUI

struct AdvancedSettingsView: View {
    @ObservedObject private var modelManager = ServiceContainer.shared.modelManagerService
    @ObservedObject private var workflowService = ServiceContainer.shared.workflowService

    var body: some View {
        VStack(spacing: 0) {
            SettingsPageHeader(String(localized: "Advanced"))
            Divider()

            Form {
                // MARK: - Recording
                Section(String(localized: "Recording")) {
                Picker(selection: Binding(
                    get: { modelManager.autoUnloadSeconds },
                    set: { modelManager.autoUnloadSeconds = $0 }
                )) {
                    Text(String(localized: "Never")).tag(0)
                    Divider()
                    Text(String(localized: "Immediate")).tag(-1)
                    Text(String(localized: "After 2 minutes")).tag(120)
                    Text(String(localized: "After 5 minutes")).tag(300)
                    Text(String(localized: "After 10 minutes")).tag(600)
                    Text(String(localized: "After 30 minutes")).tag(1800)
                    Text(String(localized: "After 1 hour")).tag(3600)
                } label: {
                    SettingsInfoLabel(
                        title: String(localized: "Auto-unload model"),
                        info: String(localized: "Automatically unloads local models from memory after inactivity. It reloads when needed. Does not affect cloud engines.")
                    )
                }

                LabeledContent {
                    HStack(spacing: 8) {
                        if workflowService.shortTranscriptionMinimumWords > 0 {
                            Text(localizedAppText("under", de: "unter"))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }

                        TextField(
                            "",
                            value: $workflowService.shortTranscriptionMinimumWords,
                            format: .number
                        )
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 44)
                        .multilineTextAlignment(.trailing)
                        .accessibilityLabel(localizedAppText("Minimum words", de: "Mindestanzahl Wörter"))

                        Text(workflowService.shortTranscriptionMinimumWords == 0
                             ? localizedAppText("Off", de: "Aus")
                             : localizedAppText("words", de: "Wörtern"))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                } label: {
                    SettingsInfoLabel(
                        title: localizedAppText(
                            "Skip AI post-processing",
                            de: "KI-Nachbearbeitung überspringen"
                        ),
                        info: localizedAppText(
                            "For short dictations, the matched workflow still controls output and actions, but the AI enhancement step is skipped. Values are limited to 0-10 words; 0 disables the skip.",
                            de: "Bei kurzen Diktaten steuert der erkannte Workflow weiterhin Ausgabe und Aktionen, aber die KI-Nachbearbeitung wird übersprungen. Werte sind auf 0-10 Wörter begrenzt; 0 deaktiviert das Überspringen."
                        )
                    )
                }

            }
            }
            .formStyle(.grouped)
            .padding(.horizontal, SettingsLayoutMetrics.pagePadding)
            .padding(.bottom, SettingsLayoutMetrics.pagePadding)
        }
        .frame(minWidth: 500, minHeight: 300)
    }
}

struct SettingsInfoLabel: View {
    let title: String
    let info: String

    var body: some View {
        HStack(spacing: 4) {
            Text(title)
            SettingsInfoButton(text: info, topic: title)
        }
    }
}

struct SettingsInfoButton: View {
    let text: String
    /// What the button explains, e.g. the setting's title. VoiceOver and other
    /// assistive apps then hear "More information about Enable Memory" instead
    /// of a row of identical "More information" buttons.
    let topic: String?

    @State private var isPresented = false

    init(text: String, topic: String? = nil) {
        self.text = text
        self.topic = topic
    }

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            Image(systemName: "info.circle")
                .imageScale(.small)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
        .help(text)
        .accessibilityLabel(infoAccessibilityLabel)
        .popover(isPresented: $isPresented, arrowEdge: .trailing) {
            Text(text)
                .font(.callout)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(12)
                .frame(width: 300, alignment: .leading)
        }
    }

    private var infoAccessibilityLabel: String {
        guard let topic = topic?.trimmingCharacters(in: .whitespacesAndNewlines), !topic.isEmpty else {
            return localizedAppText("More information", de: "Weitere Informationen", ja: "詳細情報", zh: "更多信息")
        }
        return localizedAppText(
            "More information about \(topic)",
            de: "Weitere Informationen zu \(topic)",
            ja: "\(topic)の詳細情報",
            zh: "关于“\(topic)”的更多信息"
        )
    }
}

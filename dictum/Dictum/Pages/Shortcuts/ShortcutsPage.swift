import Combine
import SwiftUI

struct ShortcutsPage: View {
    @State private var secureInput = SecureInputDiagnosticsProvider.snapshot()
    private let secureInputRefresh = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    var body: some View {
        DictumPageFrame(page: .shortcuts) {
            ScrollView {
                VStack(spacing: 22) {
                    if secureInput.isActive {
                        Banner(text: "Secure input is on in \(secureInput.userFacingOwner). Some shortcuts may not work until you leave the password field.",
                               symbol: "exclamationmark.triangle.fill", tableName: "DictumSettings") { EmptyView() }
                    }
                    DictationShortcutsSection()
                    GroupedFormSection(title: "More shortcuts", tableName: "DictumSettings") {
                        ShortcutSlotRow(title: "Workflow palette", slot: .promptPalette, separated: false)
                        ShortcutSlotRow(title: "Recorder", slot: .recorderToggle)
                        ShortcutSlotRow(title: "Recent transcriptions", slot: .recentTranscriptions)
                        ShortcutSlotRow(title: "Copy last transcription", slot: .copyLastTranscription)
                        ShortcutSlotRow(title: "Paste last transcription", slot: .pasteLastTranscription)
                        ShortcutSlotRow(title: "Undo last dictation", slot: .undoLastDictation)
                        ShortcutSlotRow(title: "Restore original text", slot: .restoreRawTranscript)
                    }
                }
                .frame(maxWidth: 600)
                .padding(.top, 4).padding(.horizontal, 28).padding(.bottom, 28)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.never)
        }
        .onReceive(secureInputRefresh) { _ in secureInput = SecureInputDiagnosticsProvider.snapshot() }
    }
}

struct DictationShortcutsSection: View {
    @ObservedObject private var dictation = DictationViewModel.shared
    @State private var conflict = false
    @AppStorage(UserDefaultsKeys.hotkeyHoldThreshold) private var storedHoldThreshold = HotkeyService.defaultHoldThreshold

    /// 两个槽都空时（例如只设了仅按住说话）按发布时的默认值显示：按住说话。
    static func primarySlot(hybrid: [UnifiedHotkey], toggle: [UnifiedHotkey]) -> HotkeySlotType {
        hybrid.isEmpty && !toggle.isEmpty ? .toggle : .hybrid
    }

    private var primarySlot: HotkeySlotType {
        Self.primarySlot(hybrid: dictation.hotkeys(for: .hybrid), toggle: dictation.hotkeys(for: .toggle))
    }
    private var hotkeys: [UnifiedHotkey] { dictation.hotkeys(for: primarySlot) }
    private var holdThreshold: Binding<Double> {
        Binding(
            get: { HotkeyService.validHoldThreshold(storedHoldThreshold) },
            set: { storedHoldThreshold = $0 }
        )
    }
    private var holdThresholdValue: Text {
        Text("\(holdThreshold.wrappedValue.formatted(.number.precision(.fractionLength(2)))) s", tableName: "DictumShell")
    }

    var body: some View {
        GroupedFormSection(title: "Dictate") {
            GroupedFormRow {
                Text("Dictate", tableName: "DictumShell")
                Spacer()
                if let primary = hotkeys.first {
                    recorder(primary, slot: primarySlot)
                    RemoveShortcutButton { dictation.removeHotkey(primary, for: primarySlot) }
                } else {
                    recorder(nil, slot: primarySlot, presentation: .dictum(emptyTitle: "Add shortcut", tableName: "DictumSettings"))
                }
            }
            if !hotkeys.isEmpty {
                GroupedFormRow(separated: true) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("External keyboard", tableName: "DictumShell")
                        Text("Use this shortcut on keyboards without an fn key.", tableName: "DictumShell")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    ForEach(Array(hotkeys.dropFirst()), id: \.self) { hotkey in
                        recorder(hotkey, slot: primarySlot)
                        RemoveShortcutButton { dictation.removeHotkey(hotkey, for: primarySlot) }
                    }
                    recorder(nil, slot: primarySlot)
                }
            }
            if conflict {
                Text("This shortcut is already assigned in dictum.", tableName: "DictumShell")
                    .foregroundStyle(DictumTheme.danger).font(DictumTheme.Typography.secondary)
                    .padding(10)
            }
            ShortcutSlotRow(title: "Translate", slot: .translation, titleTable: "DictumShell")
            CancelShortcutRow()
            GroupedFormRow(separated: true) {
                Text("When held", tableName: "DictumShell")
                Spacer()
                DictumPopup(title: "When held", selection: Binding(
                    get: { primarySlot == .hybrid },
                    set: setPushToTalk
                ), value: primarySlot == .hybrid
                    ? Text("Push to talk", tableName: "DictumShell")
                    : Text("Off", tableName: "DictumShell")) {
                    Text("Push to talk", tableName: "DictumShell").tag(true)
                    Text("Off", tableName: "DictumShell").tag(false)
                }
                // 按住方式跟着听写快捷键所在的槽走，没有快捷键时无从切换。
                .disabled(hotkeys.isEmpty)
            }
            GroupedFormRow(separated: true) {
                Text("Hold delay", tableName: "DictumShell")
                Spacer()
                Slider(value: holdThreshold, in: HotkeyService.holdThresholdRange, step: HotkeyService.holdThresholdStep)
                    .frame(width: 160)
                    .accessibilityLabel(Text("Hold delay", tableName: "DictumShell"))
                    .accessibilityValue(holdThresholdValue)
                holdThresholdValue
                    .monospacedDigit()
                    .foregroundStyle(DictumTheme.textSecondary)
                    .frame(minWidth: 48, alignment: .trailing)
            }
            ShortcutSlotRow(title: "Hold to talk only", slot: .pushToTalk)
            // 「按住快捷键」选了按住说话时，快捷键在混合槽；切换槽里留下的快捷键仍会触发，所以也列出来。
            if primarySlot == .hybrid, !dictation.hotkeys(for: .toggle).isEmpty {
                ShortcutSlotRow(title: "Press to start and stop", slot: .toggle)
            }
        }
    }

    private func recorder(_ hotkey: UnifiedHotkey?, slot: HotkeySlotType,
                          presentation: HotkeyRecorderView.Presentation = .dictum()) -> some View {
        HotkeyRecorderView(
            label: hotkey.map { HotkeyService.displayName(for: $0) } ?? "",
            title: String(localized: "Add Backup Shortcut", table: "DictumShell"),
            presentation: presentation,
            onRecord: { newHotkey in
                conflict = dictation.isHotkeyAssigned(newHotkey, excluding: slot) != nil
                    || hotkeys.contains(where: { $0 != hotkey && $0.conflicts(with: newHotkey) })
                guard !conflict else { return }
                if let hotkey { dictation.replaceHotkey(hotkey, with: newHotkey, for: slot) }
                else { dictation.addHotkey(newHotkey, for: slot) }
            },
            onClear: { if let hotkey { dictation.removeHotkey(hotkey, for: slot) } },
            hotkey: hotkey
        )
    }

    private func setPushToTalk(_ enabled: Bool) {
        let source = primarySlot
        let destination: HotkeySlotType = enabled ? .hybrid : .toggle
        guard source != destination else { return }
        for hotkey in hotkeys {
            dictation.removeHotkey(hotkey, for: source)
            dictation.addHotkey(hotkey, for: destination)
        }
    }
}

/// 「取消」一行显示和修改 `cancellationBehavior`，听写和处理中按 Esc 是否取消都由它决定。
struct CancelShortcutRow: View {
    @ObservedObject var dictation = DictationViewModel.shared

    static func title(_ behavior: CancellationBehavior) -> Text {
        switch behavior {
        case .doubleEscape: Text("Press esc twice", tableName: "DictumSettings")
        case .singleEscape: Text("Press esc", tableName: "DictumSettings")
        case .disabled: Text("Off", tableName: "DictumShell")
        }
    }

    var body: some View {
        GroupedFormRow(separated: true) {
            Text("Cancel", tableName: "DictumShell")
            Spacer()
            DictumPopup(title: "Cancel", selection: $dictation.cancellationBehavior,
                        value: Self.title(dictation.cancellationBehavior)) {
                ForEach(CancellationBehavior.allCases, id: \.self) { Self.title($0).tag($0) }
            }
        }
    }
}

/// 一个快捷键槽里的全部快捷键，每个可以单独修改或移除，末尾可以再添加一个。
struct ShortcutSlotRow: View {
    let title: LocalizedStringKey
    let slot: HotkeySlotType
    var separated = true
    var titleTable = "DictumSettings"
    @ObservedObject private var dictation = DictationViewModel.shared
    @State private var conflict = false

    var body: some View {
        let hotkeys = dictation.hotkeys(for: slot)
        GroupedFormRow(separated: separated) {
            Text(title, tableName: titleTable)
            Spacer()
            ForEach(hotkeys, id: \.self) { hotkey in
                recorder(hotkey, among: hotkeys)
                RemoveShortcutButton { dictation.removeHotkey(hotkey, for: slot) }
            }
            recorder(nil, among: hotkeys)
        }
        if conflict {
            Text("This shortcut is already assigned in dictum.", tableName: "DictumShell")
                .foregroundStyle(DictumTheme.danger).font(DictumTheme.Typography.secondary)
                .padding(10)
        }
    }

    private func recorder(_ hotkey: UnifiedHotkey?, among hotkeys: [UnifiedHotkey]) -> some View {
        HotkeyRecorderView(
            label: hotkey.map { HotkeyService.displayName(for: $0) } ?? "",
            title: String(localized: "Add shortcut", table: "DictumSettings"),
            presentation: .dictum(emptyTitle: "Add shortcut", tableName: "DictumSettings"),
            onRecord: { newHotkey in
                conflict = dictation.isHotkeyAssigned(newHotkey, excluding: slot) != nil
                    || hotkeys.contains(where: { $0 != hotkey && $0.conflicts(with: newHotkey) })
                guard !conflict else { return }
                if let hotkey { dictation.replaceHotkey(hotkey, with: newHotkey, for: slot) }
                else { dictation.addHotkey(newHotkey, for: slot) }
            },
            onClear: { if let hotkey { dictation.removeHotkey(hotkey, for: slot) } },
            hotkey: hotkey
        )
    }
}

private struct RemoveShortcutButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) { Image(systemName: "xmark") }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Remove", tableName: "DictumShell"))
    }
}

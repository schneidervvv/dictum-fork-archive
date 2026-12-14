import SwiftUI
import TypeWhisperPluginSDK

struct VoiceBarPage: View {
    @ObservedObject private var dictation = DictationViewModel.shared
    @ObservedObject private var plugins = PluginManager.shared
    @AppStorage(VoiceBarPresentation.enabledKey) private var voiceBarEnabled = true

    private var previewEngineName: String {
        dictation.livePreviewEngineId.flatMap { id in plugins.transcriptionEngines.first { $0.providerId == id }?.providerDisplayName }
            ?? String(localized: "Same as dictation", table: "DictumSettings")
    }

    var body: some View {
        DictumPageFrame(page: .voiceBar) {
            ScrollView {
                VStack(spacing: 22) {
                    GroupedFormSection(title: "Voice bar", tableName: "DictumSettings") {
                        GroupedFormToggle(title: "Voice bar", isOn: $voiceBarEnabled, separated: false, tableName: "DictumSettings")
                        ShowTextWhileSpeakingRow()
                        GroupedFormRow(separated: true) {
                            Text("Live preview engine", tableName: "DictumSettings")
                            Spacer()
                            DictumPopup(title: "Live preview engine", selection: $dictation.livePreviewEngineId, tableName: "DictumSettings",
                                        value: Text(verbatim: previewEngineName)) {
                                Text("Same as dictation", tableName: "DictumSettings").tag(nil as String?)
                                Divider()
                                ForEach(plugins.transcriptionEngines, id: \.providerId) { engine in
                                    Text(verbatim: engine.providerDisplayName)
                                        .tag(engine.providerId as String?)
                                        .disabled(!dictation.canUseEngineForPreview(engine))
                                }
                            }
                            .disabled(!dictation.indicatorTranscriptPreviewEnabled)
                        }
                    }
                    if !voiceBarEnabled {
                        LegacyIndicatorSection()
                    }
                }
                .frame(maxWidth: 600)
                .padding(.top, 4).padding(.horizontal, 28).padding(.bottom, 28)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.never)
        }
        // 旧指示器只在语音条关闭时工作，所以只在这时把它作为实时预览显示在屏幕上，开着语音条时屏幕上只有语音条。
        .onAppear { syncPreview() }
        .onChange(of: voiceBarEnabled) { _, _ in syncPreview() }
        .onDisappear { IndicatorPreviewSession.shared.stop() }
    }

    private func syncPreview() {
        if voiceBarEnabled { IndicatorPreviewSession.shared.stop() } else { IndicatorPreviewSession.shared.start() }
    }
}

/// 开关直接改正在运行的听写模型，下一次听写就生效，不用重新启动。
struct ShowTextWhileSpeakingRow: View {
    @ObservedObject var dictation = DictationViewModel.shared

    var body: some View {
        GroupedFormToggle(title: "Show text while speaking", isOn: $dictation.indicatorTranscriptPreviewEnabled, tableName: "DictumSpeech")
    }
}

/// 语音条关闭时使用的旧指示器（刘海、浮窗、极简）的全部选项。
private struct LegacyIndicatorSection: View {
    @ObservedObject private var dictation = DictationViewModel.shared
    @AppStorage(UserDefaultsKeys.showMenuBarIcon) private var showMenuBarIcon = true

    private var transcriptSize: Binding<Double> {
        Binding(
            get: { Double(dictation.indicatorTranscriptPreviewFontSizeOffset) },
            set: { dictation.indicatorTranscriptPreviewFontSizeOffset = Int($0.rounded()) }
        )
    }

    var body: some View {
        GroupedFormSection(title: "Indicator", footer: "Shown on screen as a live preview while this page is open.", tableName: "DictumSettings") {
            IndicatorStylePicker().padding(12)
            IndicatorThemePicker().padding(.horizontal, 12).padding(.bottom, 12)
            if dictation.indicatorStyle.supportsTranscriptPreview {
                GroupedFormRow(separated: true) {
                    Text("Live text size", tableName: "DictumSettings")
                    Spacer()
                    Slider(value: transcriptSize, in: 0...8, step: 1).frame(width: 160)
                        .accessibilityLabel(Text("Live text size", tableName: "DictumSettings"))
                    Text(verbatim: "\(Int(dictation.indicatorTranscriptPreviewFontSize(for: dictation.indicatorStyle))) pt")
                        .monospacedDigit().foregroundStyle(DictumTheme.textSecondary)
                        .frame(minWidth: 40, alignment: .trailing)
                }
                .disabled(!dictation.indicatorTranscriptPreviewEnabled)
            }
            popupRow("Visibility", selection: $dictation.notchIndicatorVisibility, value: visibilityTitle(dictation.notchIndicatorVisibility)) {
                ForEach(NotchIndicatorVisibility.allCases, id: \.self) { visibilityTitle($0).tag($0) }
            }
            if dictation.notchIndicatorVisibility == .never, !showMenuBarIcon {
                Text("The menu bar icon is hidden too, so nothing on screen shows that a recording is running.", tableName: "DictumSettings")
                    .font(DictumTheme.Typography.secondary).foregroundStyle(DictumTheme.warning).padding(10)
            }
            popupRow("Display", selection: $dictation.notchIndicatorDisplay, value: displayTitle(dictation.notchIndicatorDisplay)) {
                ForEach(NotchIndicatorDisplay.allCases, id: \.self) { displayTitle($0).tag($0) }
            }
            if dictation.indicatorStyle == .overlay || dictation.indicatorStyle == .minimal {
                popupRow("Position", selection: $dictation.overlayPosition, value: positionTitle(dictation.overlayPosition)) {
                    ForEach(OverlayPosition.allCases, id: \.self) { positionTitle($0).tag($0) }
                }
            }
            if dictation.indicatorStyle != .minimal {
                popupRow("Left side", selection: $dictation.notchIndicatorLeftContent, value: contentTitle(dictation.notchIndicatorLeftContent)) {
                    ForEach(NotchIndicatorContent.allCases, id: \.self) { contentTitle($0).tag($0) }
                }
            }
            popupRow("Right side", selection: $dictation.notchIndicatorRightContent, value: contentTitle(dictation.notchIndicatorRightContent)) {
                ForEach(NotchIndicatorContent.allCases, id: \.self) { contentTitle($0).tag($0) }
            }
            GroupedFormToggle(title: "Show in screen recordings and screen sharing", isOn: $dictation.indicatorVisibleInScreenCaptures, tableName: "DictumSettings")
        }
    }

    private func popupRow<Value: Hashable, Options: View>(_ title: LocalizedStringKey, selection: Binding<Value>, value: Text,
                                                         @ViewBuilder options: @escaping () -> Options) -> some View {
        GroupedFormRow(separated: true) {
            Text(title, tableName: "DictumSettings")
            Spacer()
            DictumPopup(title: title, selection: selection, tableName: "DictumSettings", value: value, options: options)
        }
    }

    private func visibilityTitle(_ value: NotchIndicatorVisibility) -> Text {
        switch value {
        case .always: Text("Always", tableName: "DictumSettings")
        case .duringActivity: Text("Only while active", tableName: "DictumSettings")
        case .never: Text("Never", tableName: "DictumSettings")
        }
    }

    private func displayTitle(_ value: NotchIndicatorDisplay) -> Text {
        switch value {
        case .activeScreen: Text("Active screen", tableName: "DictumSettings")
        case .primaryScreen: Text("Main screen", tableName: "DictumSettings")
        case .builtInScreen: Text("Built-in display", tableName: "DictumSettings")
        }
    }

    private func positionTitle(_ value: OverlayPosition) -> Text {
        switch value {
        case .top: Text("Top", tableName: "DictumSettings")
        case .bottom: Text("Bottom", tableName: "DictumSettings")
        }
    }

    private func contentTitle(_ value: NotchIndicatorContent) -> Text {
        switch value {
        case .indicator: Text("Recording dot", tableName: "DictumSettings")
        case .timer: Text("Timer", tableName: "DictumSettings")
        case .waveform: Text("Waveform", tableName: "DictumSettings")
        case .profile: Text("Workflow", tableName: "DictumSettings")
        case .none: Text("None", tableName: "DictumSettings")
        }
    }
}

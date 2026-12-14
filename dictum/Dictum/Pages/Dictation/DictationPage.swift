import SwiftUI

struct DictationPage: View {
    var body: some View {
        DictumPageFrame(page: .dictation) {
            ScrollView {
                VStack(spacing: 22) {
                    MicrophoneSection()
                    SoundsSection()
                    OtherSoundsSection()
                    TextOutputSection()
                }
                .frame(maxWidth: 600)
                .padding(.top, 4).padding(.horizontal, 28).padding(.bottom, 28)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.never)
        }
    }
}

private struct OtherSoundsSection: View {
    @ObservedObject private var dictation = DictationViewModel.shared

    var body: some View {
        GroupedFormSection(title: "Other sounds", tableName: "DictumSettings") {
            GroupedFormToggle(title: "Pause media playback", isOn: $dictation.mediaPauseEnabled, separated: false, tableName: "DictumSettings")
            GroupedFormToggle(title: "Lower system volume", isOn: $dictation.audioDuckingEnabled, tableName: "DictumSettings")
            if dictation.audioDuckingEnabled {
                GroupedFormRow(separated: true) {
                    Text("Volume while dictating", tableName: "DictumSettings")
                    Spacer()
                    Slider(value: $dictation.audioDuckingLevel, in: 0...0.5, step: 0.05)
                        .frame(width: 160)
                        .accessibilityLabel(Text("Volume while dictating", tableName: "DictumSettings"))
                        .accessibilityValue(Text(verbatim: dictation.audioDuckingLevel.formatted(.percent.precision(.fractionLength(0)))))
                    Text(verbatim: dictation.audioDuckingLevel.formatted(.percent.precision(.fractionLength(0))))
                        .monospacedDigit().foregroundStyle(DictumTheme.textSecondary)
                        .frame(minWidth: 40, alignment: .trailing)
                }
            }
        }
    }
}

private struct TextOutputSection: View {
    @ObservedObject private var dictation = DictationViewModel.shared
    @AppStorage(UserDefaultsKeys.appFormattingEnabled) private var appFormatting = true
    @AppStorage(UserDefaultsKeys.transcriptionNumberNormalizationEnabled) private var numbersToDigits = true
    @AppStorage(UserDefaultsKeys.transcriptionNumberNormalizationMinimumValue)
    private var numbersMinimum = TranscriptionNormalizationService.defaultNumberNormalizationMinimumValue
    @AppStorage(UserDefaultsKeys.stripFinalPeriodFromStandaloneValuesEnabled) private var stripFinalPeriod = true

    private var numbersValue: Text {
        guard numbersToDigits else { return Text("Off", tableName: "DictumShell") }
        switch numbersMinimum {
        case 0: return Text("All numbers", tableName: "DictumSettings")
        case 10: return Text("10 and above", tableName: "DictumSettings")
        default: return Text("100 and above", tableName: "DictumSettings")
        }
    }

    var body: some View {
        GroupedFormSection(title: "Text output", tableName: "DictumSettings") {
            // 两个剪贴板开关管不同的场景，并排放在一起，标题写明各自的范围。
            GroupedFormToggle(title: "Keep polished text on clipboard after dictation", isOn: $dictation.keepPolishedTextOnClipboard,
                              separated: false, tableName: "DictumSettings")
            GroupedFormToggle(title: "Restore clipboard after palette actions", isOn: $dictation.preserveClipboard, tableName: "DictumSettings")
            GroupedFormToggle(title: "Format for the current app", isOn: $appFormatting, tableName: "DictumSettings")
            GroupedFormRow(separated: true) {
                Text("Convert numbers to digits", tableName: "DictumSettings")
                Spacer()
                DictumPopup(title: "Convert numbers to digits", selection: Binding(
                    get: { numbersToDigits ? numbersMinimum : -1 },
                    set: { value in
                        numbersToDigits = value >= 0
                        if value >= 0 { numbersMinimum = value }
                    }
                ), tableName: "DictumSettings", value: numbersValue) {
                    Text("All numbers", tableName: "DictumSettings").tag(0)
                    Text("10 and above", tableName: "DictumSettings").tag(10)
                    Text("100 and above", tableName: "DictumSettings").tag(100)
                    Divider()
                    Text("Off", tableName: "DictumShell").tag(-1)
                }
            }
            GroupedFormToggle(title: "Remove the final period after an email, link or number", isOn: $stripFinalPeriod, tableName: "DictumSettings")
            GroupedFormToggle(title: "Show live text in the current text field", isOn: $dictation.liveFieldTranscriptEnabled, tableName: "DictumSettings")
            GroupedFormToggle(title: "Keep short or quiet clips", isOn: $dictation.transcribeShortQuietClipsAggressively, tableName: "DictumSettings")
            SpokenPunctuationRow()
        }
    }
}

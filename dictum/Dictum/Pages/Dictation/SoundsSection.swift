import AppKit
import SwiftUI

struct SoundsSection: View {
    @ObservedObject private var dictation = DictationViewModel.shared
    @State private var customSounds = SoundChoice.installedCustomSounds()

    var body: some View {
        GroupedFormSection(title: "Sound") {
            GroupedFormToggle(title: "Interaction sounds", isOn: $dictation.soundFeedbackEnabled, separated: false)
            if dictation.soundFeedbackEnabled {
                ForEach([SoundEvent.recordingStarted, .transcriptionSuccess, .error], id: \.self) { event in
                    SoundEventRow(event: event, customSounds: $customSounds)
                }
            }
        }
        .onAppear { customSounds = SoundChoice.installedCustomSounds() }
    }
}

/// 一个提示事件的声音：选择、试听，或导入自己的声音文件。
private struct SoundEventRow: View {
    let event: SoundEvent
    @Binding var customSounds: [String]
    @State private var selection: String
    private let soundService = ServiceContainer.shared.soundService

    init(event: SoundEvent, customSounds: Binding<[String]>) {
        self.event = event
        _customSounds = customSounds
        _selection = State(initialValue: ServiceContainer.shared.soundService.choice(for: event).storageKey)
    }

    var body: some View {
        GroupedFormRow(separated: true) {
            Text(verbatim: event.displayName)
            Spacer()
            DictumPopup(title: "Sound", selection: $selection, value: Text(verbatim: SoundChoice(storageKey: selection).displayName)) {
                Text("Default", tableName: "DictumSettings").tag(event.defaultChoice.storageKey)
                Divider()
                ForEach(SoundChoice.bundledSounds, id: \.name) { sound in
                    Text(verbatim: sound.displayName).tag(SoundChoice.bundled(sound.name).storageKey)
                }
                if !customSounds.isEmpty {
                    Divider()
                    ForEach(customSounds, id: \.self) { name in
                        Text(verbatim: name).tag(SoundChoice.custom(name).storageKey)
                    }
                }
                Divider()
                ForEach(SoundChoice.systemSounds, id: \.self) { name in
                    Text(verbatim: name).tag(SoundChoice.system(name).storageKey)
                }
                Divider()
                Text("None", tableName: "DictumSettings").tag(SoundChoice.none.storageKey)
            }
            Button { soundService.preview(SoundChoice(storageKey: selection)) } label: { Image(systemName: "speaker.wave.2") }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Play \(event.displayName)", tableName: "DictumSettings"))
            Button { importCustomSound() } label: { Image(systemName: "plus") }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Add a sound for \(event.displayName)", tableName: "DictumSettings"))
        }
        .onChange(of: selection) { _, value in
            let choice = SoundChoice(storageKey: value)
            soundService.updateChoice(for: event, choice: choice)
            soundService.preview(choice)
        }
    }

    private func importCustomSound() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = SoundChoice.allowedContentTypes
        panel.allowsMultipleSelection = false
        panel.message = String(localized: "Choose a sound file", table: "DictumSettings")
        guard panel.runModal() == .OK, let url = panel.url,
              let filename = try? soundService.importCustomSound(from: url) else { return }
        customSounds = SoundChoice.installedCustomSounds()
        selection = SoundChoice.custom(filename).storageKey
    }
}

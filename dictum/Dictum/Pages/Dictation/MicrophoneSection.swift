import SwiftUI

struct MicrophoneSection: View {
    @ObservedObject private var devices = ServiceContainer.shared.audioDeviceService
    @ObservedObject private var dictation = DictationViewModel.shared
    @ObservedObject private var audio = ServiceContainer.shared.audioRecordingService
    @AppStorage(UserDefaultsKeys.airPodsInstantStartEnabled) private var fasterBluetoothStart = false
    @AppStorage(UserDefaultsKeys.microphonePrerollEnabled) private var startSpeakingRightAway = false
    @State private var draggedItem: AudioInputDevicePriorityItem?

    static func showsFasterBluetoothStart(_ devices: AudioDeviceService) -> Bool {
        devices.resolvedRecordingInputSelection().usesBluetoothTransport
    }

    private var level: Float { audio.isRecording ? audio.audioLevel : devices.previewAudioLevel }

    private var automaticLabel: String {
        String(localized: "Automatic (\(devices.systemDefaultInputDeviceName ?? String(localized: "No microphone", table: "DictumShell")))", table: "DictumShell")
    }

    private var microphoneLabel: String {
        guard let device = devices.inputDevices.first(where: { $0.uid == devices.selectedDeviceUID }) else {
            return automaticLabel
        }
        return devices.displayName(for: device)
    }

    /// 只有一个可用的首选麦克风时，弹出菜单已经说明了一切；有备用麦克风或首选断开时才列出顺序。
    private var showsPriorityList: Bool {
        let list = devices.inputDevicePriorityList
        guard list.count == 1, let item = list.first else { return list.count > 1 }
        return !devices.isInputDevicePriorityItemAvailable(item)
    }

    private var silenceAlertSecondsText: String {
        String(localized: "\(dictation.silenceAlertSeconds) s", table: "DictumShell")
    }

    var body: some View {
        GroupedFormSection(title: "Microphone") {
            GroupedFormRow {
                Text("Microphone", tableName: "DictumShell")
                Spacer()
                DictumPopup(title: "Microphone", selection: Binding(get: { devices.selectedDeviceUID }, set: { devices.chooseRecordingInput($0) }),
                            value: Text(verbatim: microphoneLabel)) {
                    Text(verbatim: automaticLabel).tag(nil as String?)
                    ForEach(devices.inputDevices) { device in
                        Text(devices.displayName(for: device)).tag(Optional(device.uid))
                    }
                }
            }
            if showsPriorityList {
                ForEach(Array(devices.inputDevicePriorityList.enumerated()), id: \.element.id) { index, item in
                    priorityRow(index: index, item: item)
                        .onDrag {
                            draggedItem = item
                            return NSItemProvider(object: item.uid as NSString)
                        }
                        .onDrop(of: ["public.text"], delegate: MicrophonePriorityDropDelegate(item: item, audioDevice: devices, draggedItem: $draggedItem))
                }
            }
            GroupedFormRow(separated: true) {
                Menu {
                    if devices.inputDevicePriorityCandidates.isEmpty {
                        Text("No more microphones", tableName: "DictumSettings")
                    } else {
                        ForEach(devices.inputDevicePriorityCandidates) { device in
                            Button(devices.displayName(for: device)) { devices.addInputDeviceToPriorityList(device) }
                        }
                    }
                } label: {
                    Label { Text("Add backup microphone", tableName: "DictumSettings") } icon: { Image(systemName: "plus") }
                }
                .menuStyle(.borderlessButton).fixedSize().foregroundStyle(DictumTheme.accent)
                Spacer()
            }
            GroupedFormRow(separated: true) {
                Text("Test microphone", tableName: "DictumSettings")
                Spacer()
                HStack(spacing: 2) {
                    ForEach(0..<12) { segment in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Float(segment) < level * 12 ? DictumTheme.accent : DictumTheme.separatorStrong)
                            .frame(height: 8)
                    }
                }
                .frame(width: 120)
                .accessibilityLabel(Text("Microphone level", tableName: "DictumShell"))
                .accessibilityValue(level.formatted(.percent))
            }
            if let error = devices.previewError {
                Text(error.localizedDescription).font(DictumTheme.Typography.secondary).foregroundStyle(DictumTheme.danger).padding(10)
            }
            if let message = devices.selectedDeviceStatusMessage {
                Text(message).font(DictumTheme.Typography.secondary).foregroundStyle(DictumTheme.danger).padding(10)
            }
            if let name = devices.disconnectedDeviceName {
                Text("Microphone disconnected. Using the system default.", tableName: "DictumSettings")
                    .font(DictumTheme.Typography.secondary).foregroundStyle(DictumTheme.warning).padding(10)
                    .task(id: name) {
                        try? await Task.sleep(for: .seconds(5))
                        if devices.disconnectedDeviceName == name { devices.disconnectedDeviceName = nil }
                    }
            }
            if Self.showsFasterBluetoothStart(devices) {
                GroupedFormRow(separated: true) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Faster Bluetooth start", tableName: "DictumShell")
                        Text("Keeps the Bluetooth microphone active between dictations. Audio between dictations is discarded. This shows the orange microphone indicator, uses more battery, and keeps headset audio in call-quality mode.", tableName: "DictumShell")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle(isOn: $fasterBluetoothStart) { Text("Faster Bluetooth start", tableName: "DictumShell") }
                        .labelsHidden().toggleStyle(.switch).controlSize(.mini)
                }
                .onChange(of: fasterBluetoothStart) { _, _ in
                    audio.handleBluetoothInstantStartPreferenceChange()
                }
            } else {
                GroupedFormRow(separated: true) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Start speaking right away", tableName: "DictumSettings")
                        Text("Keeps the microphone on between dictations and holds only the last half second in memory, so your first words are not cut off. The orange microphone indicator stays on.", tableName: "DictumSettings")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle(isOn: $startSpeakingRightAway) { Text("Start speaking right away", tableName: "DictumSettings") }
                        .labelsHidden().toggleStyle(.switch).controlSize(.mini)
                }
                .onChange(of: startSpeakingRightAway) { _, _ in
                    audio.handleMicrophonePrerollPreferenceChange()
                }
            }
            GroupedFormRow(separated: true) {
                Text("Silence alert", tableName: "DictumShell")
                Spacer()
                Slider(
                    value: Binding(
                        get: { Double(dictation.silenceAlertSeconds) },
                        set: { dictation.silenceAlertSeconds = Int($0.rounded()) }
                    ),
                    in: Double(SilenceAlert.secondsRange.lowerBound)...Double(SilenceAlert.secondsRange.upperBound),
                    step: 1
                ) { Text("Silence alert", tableName: "DictumShell") }
                    .labelsHidden().controlSize(.small).frame(width: 140)
                    .disabled(!dictation.silenceAlertEnabled)
                    .accessibilityValue(Text(silenceAlertSecondsText))
                Text(verbatim: silenceAlertSecondsText)
                    .monospacedDigit()
                    .foregroundStyle(dictation.silenceAlertEnabled ? DictumTheme.textSecondary : DictumTheme.textTertiary)
                    .frame(minWidth: 36, alignment: .trailing)
                Toggle(isOn: $dictation.silenceAlertEnabled) { Text("Silence alert", tableName: "DictumShell") }
                    .labelsHidden().toggleStyle(.switch).controlSize(.mini)
            }
            GroupedFormToggle(title: "Whisper mode", isOn: $dictation.microphoneBoostEnabled, tableName: "DictumSettings")
        }
        .onAppear { updatePreview() }
        .onChange(of: dictation.state) { _, _ in updatePreview() }
        .onDisappear { devices.stopPreview() }
    }

    private func priorityRow(index: Int, item: AudioInputDevicePriorityItem) -> some View {
        let isAvailable = devices.isInputDevicePriorityItemAvailable(item)
        let count = devices.inputDevicePriorityList.count
        let name = devices.displayName(for: item)
        return GroupedFormRow(separated: true) {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(DictumTheme.textTertiary).accessibilityHidden(true)
            Text(verbatim: "\(index + 1).").monospacedDigit().foregroundStyle(DictumTheme.textSecondary)
            Text(verbatim: name).lineLimit(1).truncationMode(.middle)
            if !isAvailable {
                Text("Disconnected", tableName: "DictumSettings").font(DictumTheme.Typography.secondary).foregroundStyle(DictumTheme.warning)
            }
            Spacer()
            Button { devices.removeInputDevicePriorityItem(item) } label: { Image(systemName: "xmark") }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Remove", tableName: "DictumShell"))
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(Text("Priority \(index + 1) of \(count)", tableName: "DictumSettings"))
        .contextMenu {
            Button { move(item, by: -1) } label: { Text("Move up", tableName: "DictumSettings") }.disabled(index == 0)
            Button { move(item, by: 1) } label: { Text("Move down", tableName: "DictumSettings") }.disabled(index == count - 1)
        }
        .accessibilityAction(named: Text("Move up", tableName: "DictumSettings")) { move(item, by: -1) }
        .accessibilityAction(named: Text("Move down", tableName: "DictumSettings")) { move(item, by: 1) }
    }

    private func move(_ item: AudioInputDevicePriorityItem, by offset: Int) {
        guard let index = devices.inputDevicePriorityList.firstIndex(of: item) else { return }
        let target = index + offset
        guard devices.inputDevicePriorityList.indices.contains(target) else { return }
        devices.moveInputDevicePriorityItems(from: IndexSet(integer: index), to: offset > 0 ? target + 1 : target)
    }

    private func updatePreview() {
        #if DEBUG
        if DictumDebugAudioConfiguration.fileURL != nil { return }
        #endif
        if dictation.state == .idle { devices.startPreview() }
        else { devices.stopPreview() }
    }
}

private struct MicrophonePriorityDropDelegate: DropDelegate {
    let item: AudioInputDevicePriorityItem
    let audioDevice: AudioDeviceService
    @Binding var draggedItem: AudioInputDevicePriorityItem?

    func dropEntered(info: DropInfo) {
        guard let draggedItem,
              draggedItem != item,
              let fromIndex = audioDevice.inputDevicePriorityList.firstIndex(of: draggedItem),
              let toIndex = audioDevice.inputDevicePriorityList.firstIndex(of: item) else { return }

        let destination = toIndex > fromIndex ? toIndex + 1 : toIndex
        audioDevice.moveInputDevicePriorityItems(from: IndexSet(integer: fromIndex), to: destination)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggedItem = nil
        return true
    }
}

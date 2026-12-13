import SwiftUI

/// 主窗口的页面，按侧栏顺序排列。
enum DictumPage: String, CaseIterable, Identifiable {
    case home, history, dictionary, style, general, shortcuts, dictation, voiceBar, speech, aiModels, advanced

    var id: String { rawValue }
    var titleKey: String {
        switch self {
        case .home: "Home"
        case .history: "History"
        case .dictionary: "Dictionary"
        case .style: "Style"
        case .general: "General"
        case .shortcuts: "Shortcuts"
        case .dictation: "Dictation"
        case .voiceBar: "Voice bar"
        case .speech: "Speech"
        case .aiModels: "AI Models"
        case .advanced: "Advanced"
        }
    }
    var title: String {
        String(localized: String.LocalizationValue(titleKey), table: "DictumShell")
    }
    var symbol: String {
        switch self {
        case .home: "house"
        case .history: "clock"
        case .dictionary: "book"
        case .style: "wand.and.sparkles"
        case .general: "gearshape"
        case .shortcuts: "keyboard"
        case .dictation: "mic"
        case .voiceBar: "capsule"
        case .speech: "waveform"
        case .aiModels: "sparkles"
        case .advanced: "gearshape.2"
        }
    }
    /// ⌘1–⌘7 保持原来的页面；后加的页面接着用 ⌘8、⌘9，其余页面没有数字快捷键。
    var shortcutCharacter: Character? {
        switch self {
        case .home: "1"
        case .history: "2"
        case .dictionary: "3"
        case .style: "4"
        case .general: "5"
        case .speech: "6"
        case .aiModels: "7"
        case .shortcuts: "8"
        case .dictation: "9"
        case .voiceBar, .advanced: nil
        }
    }
    var isSettings: Bool { ![.home, .history, .dictionary, .style].contains(self) }
}

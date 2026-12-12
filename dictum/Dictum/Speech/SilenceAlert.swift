import Foundation

/// 无声提醒：开始听写、输入就绪后，设定的秒数内一直没有收到声音时，提醒检查麦克风。
enum SilenceAlert {
    static let secondsRange = 2...15
    static let defaultSeconds = 5

    static func message(seconds: Int) -> String {
        String(localized: "No sound in \(seconds) s. Check your microphone.", table: "DictumHome")
    }
}

/// 一次录音的无声提醒计时，每次录音开始时重新创建。
/// 「没有声音」与「麦克风只传来了静音」是同一个判断：到目前为止最响的缓冲 RMS 仍然是 0。
/// 真实麦克风总有底噪，峰值为 0 只出现在设备被静音、蓝牙线路没有打开或失去麦克风权限时。
struct SilenceAlertWatch {
    private var inputReadyAt: Date?
    private(set) var isAlerting = false
    private var hasAlerted = false

    /// `delay` 为 nil 表示提醒已关闭。返回 true 表示这次录音第一次出现提醒。
    mutating func update(now: Date, delay: TimeInterval?, inputReady: Bool, peakLevel: Float) -> Bool {
        if inputReady, inputReadyAt == nil { inputReadyAt = now }
        guard inputReady, let delay, let inputReadyAt, peakLevel == 0 else {
            isAlerting = false
            return false
        }
        isAlerting = now.timeIntervalSince(inputReadyAt) >= delay
        guard isAlerting, !hasAlerted else { return false }
        hasAlerted = true
        return true
    }
}

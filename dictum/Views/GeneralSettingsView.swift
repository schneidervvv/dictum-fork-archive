import AppKit

private func completeApplicationRelaunch(_ application: NSRunningApplication?, _ error: Error?) {
    guard application != nil, error == nil else { return }
    // 退出会进入 AppKit 嵌套循环，先释放主执行器，让退出清理任务能够执行。
    RunLoop.main.perform(inModes: [.default]) {
        MainActor.assumeIsolated { NSApplication.shared.terminate(nil) }
    }
}

@MainActor
enum ApplicationRelauncher {
    static func relaunch() {
        let bundleURL = Bundle.main.bundleURL
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(
            at: bundleURL,
            configuration: config,
            completionHandler: completeApplicationRelaunch
        )
    }
}

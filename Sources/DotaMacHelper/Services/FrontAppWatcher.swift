import AppKit

/// 监听前台应用变化，判断 Dota 2 是否在前台
///
/// Dota 2 的 bundle id 为 `com.valvesoftware.dota2`。
/// 同时用进程名兜底（Steam 启动的游戏偶尔 bundle id 不可用）。
@MainActor
final class FrontAppWatcher {
    private let state: AppState
    private var observer: NSObjectProtocol?

    init(state: AppState) {
        self.state = state
    }

    func start() {
        stop()

        // 初始检测
        update()
        AppLogger.watcher.info("FrontAppWatcher started (isDota2Frontmost=\(self.state.isDota2Frontmost, privacy: .public))")

        // 监听前台应用切换
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.update() }
        }
    }

    func stop() {
        if let observer = observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            self.observer = nil
            AppLogger.watcher.info("FrontAppWatcher stopped")
        }
    }

    private func update() {
        let frontApp = NSWorkspace.shared.frontmostApplication
        let isDota = isDota2(frontApp)
        if isDota != state.isDota2Frontmost {
            state.isDota2Frontmost = isDota
            AppLogger.watcher.info("Dota 2 frontmost changed: \(isDota, privacy: .public)")
        }
    }

    private func isDota2(_ app: NSRunningApplication?) -> Bool {
        guard let app = app else { return false }
        return AppMatcher.isTargetApp(
            bundleIdentifier: app.bundleIdentifier,
            localizedName: app.localizedName,
            executableName: app.executableURL?.lastPathComponent
        )
    }
}

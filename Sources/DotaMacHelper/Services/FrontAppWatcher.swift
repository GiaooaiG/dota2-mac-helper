import AppKit

/// 监听前台应用变化，判断目标应用（Dota 2 或自定义规则）是否在前台
///
/// Dota 2 的 bundle id 为 `com.valvesoftware.dota2`，
/// 同时用进程名兜底（Steam 启动的游戏偶尔 bundle id 不可用），并支持用户自定义目标应用规则。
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
        AppLogger.watcher.info("FrontAppWatcher started (isDota2Frontmost=\(self.state.isDota2Frontmost, privacy: .public), activeApp=\(self.state.activeTargetAppName ?? "none", privacy: .public))")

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

    func refreshNow() {
        update()
    }

    private func update() {
        let frontApp = NSWorkspace.shared.frontmostApplication
        let matchedName = AppMatcher.matchedAppName(
            bundleIdentifier: frontApp?.bundleIdentifier,
            localizedName: frontApp?.localizedName,
            executableName: frontApp?.executableURL?.lastPathComponent,
            customRules: state.customTargetApps
        )
        let isTarget = (matchedName != nil)
        if isTarget != state.isDota2Frontmost || matchedName != state.activeTargetAppName {
            state.activeTargetAppName = matchedName
            state.isDota2Frontmost = isTarget
            AppLogger.watcher.info("Target app frontmost changed: isTarget=\(isTarget, privacy: .public), app=\(matchedName ?? "none", privacy: .public)")
        }
    }
}

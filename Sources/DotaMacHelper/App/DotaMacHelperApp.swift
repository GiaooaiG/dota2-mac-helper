import SwiftUI

@main
struct DotaMacHelperApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .environment(appDelegate.coordinator.state)
        } label: {
            Image(systemName: appDelegate.coordinator.state.statusBarSymbol)
                .help(appDelegate.coordinator.state.statusBarTooltip)
        }
        .menuBarExtraStyle(.window)
    }
}

/// 应用协调器：持有全局状态 + 管理权限、监听与事件拦截生命周期
@MainActor
final class AppCoordinator {
    let state: AppState
    private var keyboardInterceptor: KeyboardInterceptor?
    private var frontAppWatcher: FrontAppWatcher?
    private var permissionTimer: Timer?
    private var accessibilityObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var delayedRefreshTask: Task<Void, Never>?

    private var hasRequestedPermission = false
    private var isStarted = false

    init() {
        self.state = AppState()
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        AppLogger.app.info("AppCoordinator starting")

        // 1. 初始化键盘拦截器并在配置变更时同步到后台拦截线程
        let interceptor = KeyboardInterceptor(state: state)
        interceptor.onActivityChanged = { [weak self] in
            self?.updatePermissionPolling()
        }
        interceptor.onToggleMasterRequested = { [weak self] in
            self?.state.masterEnabled.toggle()
        }
        self.keyboardInterceptor = interceptor

        state.onConfigChanged = { [weak interceptor] in
            interceptor?.updateConfig()
        }
        state.onRefreshRequested = { [weak self] in
            self?.refreshPermission()
        }
        state.onToggleLaunchAtLogin = { [weak self] enabled in
            guard let self else { return }
            let result = LaunchAtLoginService.setEnabled(enabled)
            self.state.launchAtLoginStatus = result.status
            self.state.launchAtLoginError = result.errorMessage
        }

        // 2. 监听辅助功能权限变更与系统唤醒通知
        accessibilityObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.accessibility.api"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleAccessibilityNotification()
            }
        }

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleSystemWake()
            }
        }

        // 3. 启动前台应用检测
        let watcher = FrontAppWatcher(state: state)
        state.onTargetAppsChanged = { [weak watcher] in
            watcher?.refreshNow()
        }
        watcher.start()
        self.frontAppWatcher = watcher

        // 4. 首次权限检查（若已授权会直接启动拦截器，并按需调度自适应权限轮询）
        refreshPermission()
    }

    func stop() {
        guard isStarted else { return }
        isStarted = false
        AppLogger.app.info("AppCoordinator stopping")

        permissionTimer?.invalidate()
        permissionTimer = nil

        delayedRefreshTask?.cancel()
        delayedRefreshTask = nil

        if let accessibilityObserver {
            DistributedNotificationCenter.default().removeObserver(accessibilityObserver)
            self.accessibilityObserver = nil
        }
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }

        state.onConfigChanged = nil
        state.onTargetAppsChanged = nil
        state.onRefreshRequested = nil
        state.onToggleLaunchAtLogin = nil

        frontAppWatcher?.stop()
        frontAppWatcher = nil

        keyboardInterceptor?.onToggleMasterRequested = nil
        keyboardInterceptor?.stop()
        keyboardInterceptor = nil
    }

    func refreshPermission() {
        refreshPermission(forceTapRetry: true)
    }

    private func refreshPermission(forceTapRetry: Bool) {
        let oldGranted = state.hasAccessibilityPermission
        if hasRequestedPermission {
            // 后续检查：不弹框
            state.hasAccessibilityPermission = AccessibilityPermission.check()
        } else {
            // 首次：弹系统对话框引导授权
            hasRequestedPermission = true
            state.hasAccessibilityPermission = AccessibilityPermission.request()
        }
        let previousLoginStatus = state.launchAtLoginStatus
        let currentLoginStatus = LaunchAtLoginService.currentStatus()
        state.launchAtLoginStatus = currentLoginStatus
        if currentLoginStatus != previousLoginStatus &&
            (currentLoginStatus == .enabled || currentLoginStatus == .disabled) {
            state.launchAtLoginError = nil
        }

        // 权限状态变化或拦截器尚未就绪时同步拦截器
        let newGranted = state.hasAccessibilityPermission
        if newGranted != oldGranted {
            AppLogger.permission.info("Accessibility permission changed: \(newGranted, privacy: .public)")
            if newGranted {
                startInterceptorIfAvailable()
            } else {
                state.needsInputMonitoringHint = false
                keyboardInterceptor?.stop()
            }
        } else if newGranted && !state.isInterceptorActive {
            if forceTapRetry || !state.needsInputMonitoringHint || AccessibilityPermission.checkInputMonitoring() {
                startInterceptorIfAvailable()
            }
        }

        updatePermissionPolling()
    }

    private func startInterceptorIfAvailable() {
        guard let interceptor = keyboardInterceptor else { return }
        let result = interceptor.start()
        if result != .started {
            AppLogger.interceptor.notice("EventTap start incomplete: \(String(describing: result), privacy: .public)")
        }
    }

    private func updatePermissionPolling() {
        guard isStarted else {
            permissionTimer?.invalidate()
            permissionTimer = nil
            return
        }

        let needsPolling = !state.hasAccessibilityPermission || !state.isInterceptorActive
        if needsPolling {
            guard permissionTimer == nil else { return }
            AppLogger.permission.debug("Scheduling adaptive permission polling (2s)")
            permissionTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshPermission(forceTapRetry: false)
                }
            }
        } else if let timer = permissionTimer {
            timer.invalidate()
            permissionTimer = nil
            AppLogger.permission.debug("Stopped adaptive permission polling")
        }
    }

    private func handleAccessibilityNotification() {
        AppLogger.permission.debug("Received com.apple.accessibility.api notification")
        refreshPermission(forceTapRetry: true)
        delayedRefreshTask?.cancel()
        delayedRefreshTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            self?.refreshPermission(forceTapRetry: true)
        }
    }

    private func handleSystemWake() {
        AppLogger.app.info("System woke from sleep; checking permissions and EventTap health")
        refreshPermission(forceTapRetry: true)
        keyboardInterceptor?.ensureHealthyAfterWake()
        updatePermissionPolling()
    }
}

/// AppDelegate：在 applicationDidFinishLaunching 启动协调器，退出时优雅清理
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = AppCoordinator()

    func applicationDidFinishLaunching(_ notification: Notification) {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return
        }
        coordinator.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return
        }
        coordinator.stop()
    }
}

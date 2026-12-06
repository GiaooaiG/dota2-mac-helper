import Foundation
import SwiftUI

/// 全局应用状态：持久化开关 + 运行时状态 + 业务计算属性
///
/// 所有可变属性通过 `didSet` 自动持久化到 `UserDefaults`。
/// 标记 `@MainActor` 以配合 SwiftUI UI 与主线程协调器调度；
/// 拦截线程通过锁保护的 `InterceptorConfig` 快照读取配置。
@MainActor
@Observable
final class AppState {
    // MARK: - 持久化设置（didSet 自动保存）

    /// 总开关
    var masterEnabled: Bool {
        didSet { persistAndNotify() }
    }
    /// 屏蔽 Command+Q/W
    var blockCmdQ: Bool {
        didSet { persistAndNotify() }
    }
    /// 屏蔽 Command+H/M
    var blockCmdHM: Bool {
        didSet { persistAndNotify() }
    }
    /// 屏蔽 Command+Space
    var blockCmdSpace: Bool {
        didSet { persistAndNotify() }
    }
    /// 交换左 Command / Option
    var swapLeftCmdOpt: Bool {
        didSet { persistAndNotify() }
    }
    /// 交换右 Command / Option
    var swapRightCmdOpt: Bool {
        didSet { persistAndNotify() }
    }
    /// F1-F12 回归标准功能键
    var fkeysAsStandard: Bool {
        didSet { persistAndNotify() }
    }
    /// 生效范围
    var scope: ScopeMode {
        didSet { persistAndNotify() }
    }
    /// 自定义目标应用规则
    var customTargetApps: [TargetAppRule] {
        didSet {
            guard !isBatchUpdating else { return }
            persistAndNotify()
            onTargetAppsChanged?()
        }
    }
    /// 全局开关快捷键
    var toggleHotkey: HotkeyBinding? {
        didSet { persistAndNotify() }
    }

    // MARK: - 运行时状态（不持久化）

    /// 是否已获得可访问性权限
    var hasAccessibilityPermission: Bool = false {
        didSet { onConfigChanged?() }
    }
    /// 目标应用（Dota 2 或自定义规则）是否在前台
    var isDota2Frontmost: Bool = false {
        didSet { onConfigChanged?() }
    }
    /// 当前命中的前台目标应用显示名称
    var activeTargetAppName: String? = nil
    /// 是否正在录制全局快捷键
    var isRecordingHotkey: Bool = false {
        didSet { onConfigChanged?() }
    }
    /// event tap 是否已就绪（运行中或闲置挂起）
    var isInterceptorActive: Bool = false
    /// 是否需要提示用户检查 macOS 输入监控权限
    var needsInputMonitoringHint: Bool = false
    /// 登录时自动启动状态
    var launchAtLoginStatus: LaunchAtLoginStatus = .disabled
    /// 登录自启操作错误提示
    var launchAtLoginError: String? = nil

    @ObservationIgnored private var isBatchUpdating = false

    /// 拦截配置变更回调（用于同步拦截线程配置并释放残留修饰键 / F 键）
    @ObservationIgnored var onConfigChanged: (@MainActor () -> Void)?
    /// 自定义目标应用列表变更回调（用于刷新前台应用匹配状态）
    @ObservationIgnored var onTargetAppsChanged: (@MainActor () -> Void)?
    /// 手动刷新权限与拦截器健康状态回调
    @ObservationIgnored var onRefreshRequested: (@MainActor () -> Void)?
    /// 切换登录自启回调
    @ObservationIgnored var onToggleLaunchAtLogin: (@MainActor (Bool) -> Void)?

    // MARK: - 计算属性

    /// 当前是否应该拦截键盘（综合判断）
    var shouldIntercept: Bool {
        guard masterEnabled, hasAccessibilityPermission, !isRecordingHotkey else { return false }
        switch scope {
        case .global: return true
        case .dotaOnly: return isDota2Frontmost
        }
    }

    /// 拦截器已就绪但当前处于闲置挂起状态
    var isTapSuspended: Bool {
        !shouldIntercept && isInterceptorActive
    }

    /// 供键盘拦截器使用的不可变配置快照
    var interceptorConfig: InterceptorConfig {
        InterceptorConfig(
            shouldIntercept: shouldIntercept,
            blockCmdQ: blockCmdQ,
            blockCmdHM: blockCmdHM,
            blockCmdSpace: blockCmdSpace,
            swapLeftCmdOpt: swapLeftCmdOpt,
            swapRightCmdOpt: swapRightCmdOpt,
            fkeysAsStandard: fkeysAsStandard,
            toggleHotkey: isRecordingHotkey ? nil : toggleHotkey
        )
    }

    /// 状态栏图标 tooltip
    var statusBarTooltip: String {
        if !hasAccessibilityPermission { return "Dota Mac 助手 — 需要可访问性权限" }
        if needsInputMonitoringHint { return "Dota Mac 助手 — 可能需要输入监控权限" }
        if !masterEnabled { return "Dota Mac 助手 — 已关闭" }
        if !isInterceptorActive { return "Dota Mac 助手 — 拦截器未启动" }
        if shouldIntercept && isInterceptorActive {
            return "Dota Mac 助手 — 运行中（\(scope.label)）"
        }
        return "Dota Mac 助手 — 待机（\(scope.label)）"
    }

    /// 状态栏 SF Symbol
    var statusBarSymbol: String {
        if !hasAccessibilityPermission || needsInputMonitoringHint { return "exclamationmark.shield" }
        if !masterEnabled { return "gamecontroller" }
        if !isInterceptorActive { return "exclamationmark.triangle" }
        if shouldIntercept && isInterceptorActive { return "gamecontroller.fill" }
        return "gamecontroller"
    }

    // MARK: - 持久化

    private let defaults: UserDefaults
    private let settingsKey = "com.dotamac.helper.settings.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let snap: SettingsSnapshot
        if let data = defaults.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(SettingsSnapshot.self, from: data) {
            snap = decoded
        } else {
            snap = .defaultValues
        }

        self.masterEnabled = snap.masterEnabled
        self.blockCmdQ = snap.blockCmdQ
        self.blockCmdHM = snap.blockCmdHM
        self.blockCmdSpace = snap.blockCmdSpace
        self.swapLeftCmdOpt = snap.swapLeftCmdOpt
        self.swapRightCmdOpt = snap.swapRightCmdOpt
        self.fkeysAsStandard = snap.fkeysAsStandard
        self.scope = snap.scope
        self.customTargetApps = snap.customTargetApps
        self.toggleHotkey = snap.toggleHotkey
    }

    private func persistAndNotify() {
        guard !isBatchUpdating else { return }
        save()
        onConfigChanged?()
    }

    private func save() {
        let snap = SettingsSnapshot(
            masterEnabled: masterEnabled,
            blockCmdQ: blockCmdQ,
            blockCmdHM: blockCmdHM,
            blockCmdSpace: blockCmdSpace,
            swapLeftCmdOpt: swapLeftCmdOpt,
            swapRightCmdOpt: swapRightCmdOpt,
            fkeysAsStandard: fkeysAsStandard,
            scope: scope,
            customTargetApps: customTargetApps,
            toggleHotkey: toggleHotkey
        )
        if let data = try? JSONEncoder().encode(snap) {
            defaults.set(data, forKey: settingsKey)
        }
    }

    // MARK: - 业务方法

    /// 添加自定义目标应用（规范化并阻止与内置 Dota 2 或已有规则重复）
    @discardableResult
    func addCustomTargetApp(bundleIdentifier: String, displayName: String? = nil) -> Bool {
        guard let rule = TargetAppRule.normalized(bundleIdentifier: bundleIdentifier, displayName: displayName) else {
            return false
        }
        guard !AppMatcher.dotaBundleIds.contains(rule.bundleIdentifier) else {
            return false
        }
        guard !customTargetApps.contains(where: { $0.bundleIdentifier == rule.bundleIdentifier }) else {
            return false
        }
        customTargetApps.append(rule)
        return true
    }

    /// 移除指定 Bundle ID 的自定义目标应用
    func removeCustomTargetApp(bundleIdentifier: String) {
        let target = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard customTargetApps.contains(where: { $0.bundleIdentifier == target }) else {
            return
        }
        customTargetApps.removeAll { $0.bundleIdentifier == target }
    }

    /// 恢复所有持久化设置到默认值（批量重置，仅保存与同步一次）
    func resetToDefaults() {
        let defaults = SettingsSnapshot.defaultValues
        isBatchUpdating = true
        masterEnabled = defaults.masterEnabled
        blockCmdQ = defaults.blockCmdQ
        blockCmdHM = defaults.blockCmdHM
        blockCmdSpace = defaults.blockCmdSpace
        swapLeftCmdOpt = defaults.swapLeftCmdOpt
        swapRightCmdOpt = defaults.swapRightCmdOpt
        fkeysAsStandard = defaults.fkeysAsStandard
        scope = defaults.scope
        customTargetApps = defaults.customTargetApps
        toggleHotkey = defaults.toggleHotkey
        isBatchUpdating = false

        save()
        onConfigChanged?()
        onTargetAppsChanged?()
    }
}

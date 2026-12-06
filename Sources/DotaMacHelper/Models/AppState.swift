import Foundation
import SwiftUI

/// 全局应用状态：持久化开关 + 运行时状态 + 业务计算属性
///
/// 所有可变属性通过 `didSet` 自动持久化到 `UserDefaults`。
/// 标记 `@MainActor` 因为 CGEventTap 回调在 main run loop 触发，
/// 且 SwiftUI UI 也运行在 main actor。
@MainActor
@Observable
final class AppState {
    // MARK: - 持久化设置（didSet 自动保存）

    /// 总开关
    var masterEnabled: Bool {
        didSet {
            save()
            onConfigChanged?()
        }
    }
    /// 屏蔽 Command+Q
    var blockCmdQ: Bool {
        didSet {
            save()
            onConfigChanged?()
        }
    }
    /// 交换左 Command / Option
    var swapLeftCmdOpt: Bool {
        didSet {
            save()
            onConfigChanged?()
        }
    }
    /// 交换右 Command / Option
    var swapRightCmdOpt: Bool {
        didSet {
            save()
            onConfigChanged?()
        }
    }
    /// F1-F12 回归标准功能键
    var fkeysAsStandard: Bool {
        didSet {
            save()
            onConfigChanged?()
        }
    }
    /// 生效范围
    var scope: ScopeMode {
        didSet {
            save()
            onConfigChanged?()
        }
    }

    // MARK: - 运行时状态（不持久化）

    /// 是否已获得可访问性权限
    var hasAccessibilityPermission: Bool = false {
        didSet { onConfigChanged?() }
    }
    /// Dota 2 是否在前台
    var isDota2Frontmost: Bool = false {
        didSet { onConfigChanged?() }
    }
    /// event tap 是否真的在运行（系统可能禁用）
    var isInterceptorActive: Bool = false
    /// 权限检查是否已完成（首次启动用）
    var permissionChecked: Bool = false

    /// 拦截配置变更回调（用于即时释放残留修饰键 / F 键）
    @ObservationIgnored var onConfigChanged: (@MainActor () -> Void)?

    // MARK: - 计算属性

    /// 当前是否应该拦截键盘（综合判断）
    var shouldIntercept: Bool {
        guard masterEnabled, hasAccessibilityPermission else { return false }
        switch scope {
        case .global: return true
        case .dotaOnly: return isDota2Frontmost
        }
    }

    /// 供键盘拦截器使用的不可变配置快照
    var interceptorConfig: InterceptorConfig {
        InterceptorConfig(
            shouldIntercept: shouldIntercept,
            blockCmdQ: blockCmdQ,
            swapLeftCmdOpt: swapLeftCmdOpt,
            swapRightCmdOpt: swapRightCmdOpt,
            fkeysAsStandard: fkeysAsStandard
        )
    }

    /// 状态栏图标 tooltip
    var statusBarTooltip: String {
        if !masterEnabled { return "Dota Mac 助手 — 已关闭" }
        if !hasAccessibilityPermission { return "Dota Mac 助手 — 需要可访问性权限" }
        if shouldIntercept {
            return "Dota Mac 助手 — 运行中（\(scope.label)）"
        }
        return "Dota Mac 助手 — 待机（\(scope.label)）"
    }

    /// 状态栏 SF Symbol
    var statusBarSymbol: String {
        if !hasAccessibilityPermission { return "exclamationmark.shield" }
        if !masterEnabled { return "gamecontroller" }
        if shouldIntercept { return "gamecontroller.fill" }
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
        self.swapLeftCmdOpt = snap.swapLeftCmdOpt
        self.swapRightCmdOpt = snap.swapRightCmdOpt
        self.fkeysAsStandard = snap.fkeysAsStandard
        self.scope = snap.scope
    }

    private func save() {
        let snap = SettingsSnapshot(
            masterEnabled: masterEnabled,
            blockCmdQ: blockCmdQ,
            swapLeftCmdOpt: swapLeftCmdOpt,
            swapRightCmdOpt: swapRightCmdOpt,
            fkeysAsStandard: fkeysAsStandard,
            scope: scope
        )
        if let data = try? JSONEncoder().encode(snap) {
            defaults.set(data, forKey: settingsKey)
        }
    }

    // MARK: - 业务方法

    /// 一键开启所有功能
    func enableAll() {
        blockCmdQ = true
        swapLeftCmdOpt = true
        swapRightCmdOpt = true
        fkeysAsStandard = true
    }

    /// 一键关闭所有功能（保留总开关状态）
    func disableAllFeatures() {
        blockCmdQ = false
        swapLeftCmdOpt = false
        swapRightCmdOpt = false
        fkeysAsStandard = false
    }
}

@preconcurrency import ApplicationServices
@preconcurrency import CoreGraphics
import AppKit

/// 可访问性及输入监控权限管理
///
/// CGEventTap 需要可访问性权限（Accessibility）。
/// macOS Sequoia (15) 起部分环境还可能需要「输入监控」权限，运行时按需引导。
enum AccessibilityPermission {

    /// 仅检查可访问性权限是否已授权（不弹框）
    static func check() -> Bool {
        AXIsProcessTrusted()
    }

    /// 请求可访问性权限：首次调用会弹系统对话框引导用户去「系统设置 > 隐私与安全 > 可访问性」
    @discardableResult
    static func request() -> Bool {
        let options: NSDictionary = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ]
        let trusted = AXIsProcessTrustedWithOptions(options)
        AppLogger.permission.info("Requested Accessibility permission (trusted=\(trusted, privacy: .public))")
        return trusted
    }

    /// 检查是否已获得「输入监控」权限（不弹框）
    static func checkInputMonitoring() -> Bool {
        CGPreflightListenEventAccess()
    }

    /// 请求「输入监控」权限（macOS 15+ 必要时引导授权）
    @discardableResult
    static func requestInputMonitoring() -> Bool {
        let granted = CGRequestListenEventAccess()
        AppLogger.permission.info("Requested Input Monitoring permission (granted=\(granted, privacy: .public))")
        return granted
    }

    /// 直接打开系统设置的「可访问性」面板
    static func openSystemSettings() {
        AppLogger.permission.info("Opening Accessibility system settings")
        // macOS 13+ (Ventura/Sequoia/Tahoe) System Settings URL scheme
        // 兼容多种 URL 写法，按优先级尝试
        let urls: [URL] = [
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!,
            URL(string: "x-apple.systempreferences:com.apple.settings.preference.privacy?Privacy_Accessibility")!,
            URL(string: "x-apple.systempreferences:com.apple.preference.security")!,
        ]
        for url in urls {
            if NSWorkspace.shared.open(url) { return }
        }
        AppLogger.permission.warning("Failed to open Accessibility system settings URL")
    }

    /// 直接打开系统设置的「输入监控」面板
    static func openInputMonitoringSettings() {
        AppLogger.permission.info("Opening Input Monitoring system settings")
        let urls: [URL] = [
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!,
            URL(string: "x-apple.systempreferences:com.apple.settings.preference.privacy?Privacy_ListenEvent")!,
            URL(string: "x-apple.systempreferences:com.apple.preference.security")!,
        ]
        for url in urls {
            if NSWorkspace.shared.open(url) { return }
        }
        AppLogger.permission.warning("Failed to open Input Monitoring system settings URL")
    }
}

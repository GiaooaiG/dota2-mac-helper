import Foundation
import ServiceManagement

/// 登录时自动启动状态（对应 `SMAppService.mainApp.status`）
enum LaunchAtLoginStatus: Equatable, Sendable {
    case enabled
    case requiresApproval
    case disabled
    case unavailable

    var label: String {
        switch self {
        case .enabled: return "已启用"
        case .requiresApproval: return "需在系统设置中批准"
        case .disabled: return "未启用"
        case .unavailable: return "不可用"
        }
    }
}

/// 原生登录自启管理（macOS 13+ SMAppService）
@MainActor
enum LaunchAtLoginService {
    static func currentStatus() -> LaunchAtLoginStatus {
        switch SMAppService.mainApp.status {
        case .enabled:
            return .enabled
        case .requiresApproval:
            return .requiresApproval
        case .notRegistered:
            return .disabled
        case .notFound:
            return .unavailable
        @unknown default:
            return .unavailable
        }
    }

    static func setEnabled(_ enabled: Bool) -> (status: LaunchAtLoginStatus, errorMessage: String?) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
                AppLogger.app.info("Launch at login registered")
            } else {
                try SMAppService.mainApp.unregister()
                AppLogger.app.info("Launch at login unregistered")
            }
            return (currentStatus(), nil)
        } catch {
            AppLogger.app.error(
                "Failed to \(enabled ? "register" : "unregister", privacy: .public) launch at login: \(error.localizedDescription, privacy: .public)"
            )
            let status = currentStatus()
            if enabled && status == .requiresApproval {
                return (status, nil)
            }
            let message = enabled
                ? "无法启用登录自启：请将 DotaMacHelper.app 移至「应用程序」文件夹并确保签名有效（\(error.localizedDescription)）。"
                : "无法关闭登录自启：请在「系统设置 > 通用 > 登录项」中手动管理（\(error.localizedDescription)）。"
            return (status, message)
        }
    }

    static func openLoginItemsSettings() {
        AppLogger.app.info("Opening Login Items system settings")
        SMAppService.openSystemSettingsLoginItems()
    }
}

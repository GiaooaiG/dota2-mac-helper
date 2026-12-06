import OSLog

/// 结构化系统日志（OSLog）
enum AppLogger: Sendable {
    static let app = Logger(subsystem: "com.dotamac.helper", category: "app")
    static let interceptor = Logger(subsystem: "com.dotamac.helper", category: "interceptor")
    static let permission = Logger(subsystem: "com.dotamac.helper", category: "permission")
    static let watcher = Logger(subsystem: "com.dotamac.helper", category: "watcher")
}

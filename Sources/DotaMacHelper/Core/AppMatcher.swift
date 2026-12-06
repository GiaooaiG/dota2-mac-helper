import Foundation

public enum AppMatcher: Sendable {
    public static let dotaBundleIds: Set<String> = [
        "com.valvesoftware.dota2",
    ]

    public static let dotaProcessKeywords: Set<String> = [
        "dota2",
    ]

    public static func isTargetApp(
        bundleIdentifier: String?,
        localizedName: String?,
        executableName: String?
    ) -> Bool {
        if let bid = bundleIdentifier?.lowercased(),
           dotaBundleIds.contains(bid) {
            return true
        }
        if let name = localizedName?.lowercased(),
           dotaProcessKeywords.contains(where: { name.contains($0) }) {
            return true
        }
        if let exec = executableName?.lowercased(),
           dotaProcessKeywords.contains(where: { exec.contains($0) }) {
            return true
        }
        return false
    }
}

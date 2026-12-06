import Foundation

/// 自定义目标应用匹配规则（Bundle ID 规范化为去空白小写）
public struct TargetAppRule: Codable, Equatable, Hashable, Identifiable, Sendable {
    public var id: String { bundleIdentifier }
    public let bundleIdentifier: String
    public let displayName: String

    public init(bundleIdentifier: String, displayName: String) {
        self.bundleIdentifier = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self.displayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func normalized(bundleIdentifier: String, displayName: String? = nil) -> TargetAppRule? {
        let trimmedRawId = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedRawId.isEmpty,
              trimmedRawId.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else {
            return nil
        }

        let trimmedName = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedName = trimmedName.isEmpty ? trimmedRawId : trimmedName
        return TargetAppRule(bundleIdentifier: trimmedRawId.lowercased(), displayName: resolvedName)
    }

    private enum CodingKeys: String, CodingKey {
        case bundleIdentifier
        case displayName
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawBundleId = try container.decode(String.self, forKey: .bundleIdentifier)
        let trimmedRawId = rawBundleId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedRawId.isEmpty,
              trimmedRawId.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else {
            throw DecodingError.dataCorruptedError(
                forKey: .bundleIdentifier,
                in: container,
                debugDescription: "bundleIdentifier must not be empty or contain whitespace"
            )
        }

        let rawDisplayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        self.bundleIdentifier = trimmedRawId.lowercased()
        self.displayName = rawDisplayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? trimmedRawId
    }
}

public enum AppMatcher: Sendable {
    public static let dotaBundleIds: Set<String> = [
        "com.valvesoftware.dota2",
    ]

    public static let dotaProcessKeywords: Set<String> = [
        "dota2",
    ]

    public static func matchedAppName(
        bundleIdentifier: String?,
        localizedName: String?,
        executableName: String?,
        customRules: [TargetAppRule] = []
    ) -> String? {
        let normalizedBundleId = bundleIdentifier?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        if let bid = normalizedBundleId,
           dotaBundleIds.contains(bid) {
            return "Dota 2"
        }
        if let name = localizedName?.lowercased(),
           dotaProcessKeywords.contains(where: { name.contains($0) }) {
            return "Dota 2"
        }
        if let exec = executableName?.lowercased(),
           dotaProcessKeywords.contains(where: { exec.contains($0) }) {
            return "Dota 2"
        }

        if let bid = normalizedBundleId,
           !bid.isEmpty,
           let rule = customRules.first(where: { $0.bundleIdentifier == bid }) {
            if !rule.displayName.isEmpty {
                return rule.displayName
            }
            if let localized = localizedName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !localized.isEmpty {
                return localized
            }
            return bid
        }

        return nil
    }

    public static func isTargetApp(
        bundleIdentifier: String?,
        localizedName: String?,
        executableName: String?,
        customRules: [TargetAppRule] = []
    ) -> Bool {
        matchedAppName(
            bundleIdentifier: bundleIdentifier,
            localizedName: localizedName,
            executableName: executableName,
            customRules: customRules
        ) != nil
    }
}

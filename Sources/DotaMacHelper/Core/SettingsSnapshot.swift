import Foundation

/// 拦截生效范围
public enum ScopeMode: String, CaseIterable, Codable, Sendable {
    case global
    case dotaOnly

    public var label: String {
        switch self {
        case .global: return "全局生效"
        case .dotaOnly: return "仅 Dota 2 生效"
        }
    }
}

private struct FailableDecodable<Element: Decodable>: Decodable {
    let element: Element?

    init(from decoder: Decoder) throws {
        self.element = try? Element(from: decoder)
    }
}

/// 持久化的设置快照（向后兼容缺省字段与未知范围值）
public struct SettingsSnapshot: Codable, Equatable, Sendable {
    public var masterEnabled: Bool
    public var blockCmdQ: Bool
    public var blockCmdHM: Bool
    public var blockCmdSpace: Bool
    public var swapLeftCmdOpt: Bool
    public var swapRightCmdOpt: Bool
    public var fkeysAsStandard: Bool
    public var scope: ScopeMode
    public var customTargetApps: [TargetAppRule]
    public var toggleHotkey: HotkeyBinding?

    public static let defaultValues = SettingsSnapshot(
        masterEnabled: false,
        blockCmdQ: true,
        blockCmdHM: false,
        blockCmdSpace: false,
        swapLeftCmdOpt: true,
        swapRightCmdOpt: true,
        fkeysAsStandard: true,
        scope: .dotaOnly,
        customTargetApps: [],
        toggleHotkey: nil
    )

    public init(
        masterEnabled: Bool = false,
        blockCmdQ: Bool = true,
        blockCmdHM: Bool = false,
        blockCmdSpace: Bool = false,
        swapLeftCmdOpt: Bool = true,
        swapRightCmdOpt: Bool = true,
        fkeysAsStandard: Bool = true,
        scope: ScopeMode = .dotaOnly,
        customTargetApps: [TargetAppRule] = [],
        toggleHotkey: HotkeyBinding? = nil
    ) {
        self.masterEnabled = masterEnabled
        self.blockCmdQ = blockCmdQ
        self.blockCmdHM = blockCmdHM
        self.blockCmdSpace = blockCmdSpace
        self.swapLeftCmdOpt = swapLeftCmdOpt
        self.swapRightCmdOpt = swapRightCmdOpt
        self.fkeysAsStandard = fkeysAsStandard
        self.scope = scope
        self.customTargetApps = customTargetApps
        self.toggleHotkey = toggleHotkey
    }

    private enum CodingKeys: String, CodingKey {
        case masterEnabled
        case blockCmdQ
        case blockCmdHM
        case blockCmdSpace
        case swapLeftCmdOpt
        case swapRightCmdOpt
        case fkeysAsStandard
        case scope
        case customTargetApps
        case toggleHotkey
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Self.defaultValues

        self.masterEnabled = try container.decodeIfPresent(Bool.self, forKey: .masterEnabled) ?? defaults.masterEnabled
        self.blockCmdQ = try container.decodeIfPresent(Bool.self, forKey: .blockCmdQ) ?? defaults.blockCmdQ
        self.blockCmdHM = try container.decodeIfPresent(Bool.self, forKey: .blockCmdHM) ?? false
        self.blockCmdSpace = try container.decodeIfPresent(Bool.self, forKey: .blockCmdSpace) ?? false
        self.swapLeftCmdOpt = try container.decodeIfPresent(Bool.self, forKey: .swapLeftCmdOpt) ?? defaults.swapLeftCmdOpt
        self.swapRightCmdOpt = try container.decodeIfPresent(Bool.self, forKey: .swapRightCmdOpt) ?? defaults.swapRightCmdOpt
        self.fkeysAsStandard = try container.decodeIfPresent(Bool.self, forKey: .fkeysAsStandard) ?? defaults.fkeysAsStandard

        if let scopeRaw = try? container.decodeIfPresent(String.self, forKey: .scope),
           let parsedScope = ScopeMode(rawValue: scopeRaw) {
            self.scope = parsedScope
        } else {
            self.scope = defaults.scope
        }

        var seenBundleIds = Set<String>()
        var decodedApps: [TargetAppRule] = []
        if let failableRules = try? container.decodeIfPresent([FailableDecodable<TargetAppRule>].self, forKey: .customTargetApps) {
            for wrapper in failableRules {
                guard let rule = wrapper.element else { continue }
                if seenBundleIds.insert(rule.bundleIdentifier).inserted {
                    decodedApps.append(rule)
                }
            }
        }
        self.customTargetApps = decodedApps

        self.toggleHotkey = (try? container.decodeIfPresent(HotkeyBinding.self, forKey: .toggleHotkey)) ?? nil
    }
}

/// 拦截器所需的不可变配置快照
public struct InterceptorConfig: Equatable, Sendable {
    public var shouldIntercept: Bool
    public var blockCmdQ: Bool
    public var blockCmdHM: Bool
    public var blockCmdSpace: Bool
    public var swapLeftCmdOpt: Bool
    public var swapRightCmdOpt: Bool
    public var fkeysAsStandard: Bool
    public var toggleHotkey: HotkeyBinding?

    /// EventTap 是否需要保持启用（拦截生效或配置了全局开关快捷键时保持激活）
    public var needsTapActive: Bool { shouldIntercept || toggleHotkey != nil }

    public init(
        shouldIntercept: Bool,
        blockCmdQ: Bool,
        blockCmdHM: Bool = false,
        blockCmdSpace: Bool = false,
        swapLeftCmdOpt: Bool,
        swapRightCmdOpt: Bool,
        fkeysAsStandard: Bool,
        toggleHotkey: HotkeyBinding? = nil
    ) {
        self.shouldIntercept = shouldIntercept
        self.blockCmdQ = blockCmdQ
        self.blockCmdHM = blockCmdHM
        self.blockCmdSpace = blockCmdSpace
        self.swapLeftCmdOpt = swapLeftCmdOpt
        self.swapRightCmdOpt = swapRightCmdOpt
        self.fkeysAsStandard = fkeysAsStandard
        self.toggleHotkey = toggleHotkey
    }
}

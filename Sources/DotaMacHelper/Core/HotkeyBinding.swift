import Foundation

/// 全局开关快捷键绑定（纯 Swift，无 AppKit/CG 依赖）
public struct HotkeyBinding: Codable, Equatable, Hashable, Sendable {
    public let keyCode: UInt16
    public let modifiers: UInt64

    public static let supportedModifierMask: UInt64 =
        PublicModifierMask.maskControl |
        PublicModifierMask.maskAlternate |
        PublicModifierMask.maskShift |
        PublicModifierMask.maskCommand

    public static let requiredModifierMask: UInt64 =
        PublicModifierMask.maskControl |
        PublicModifierMask.maskAlternate |
        PublicModifierMask.maskCommand

    private static let modifierOnlyKeyCodes: Set<UInt16> = [
        0x36, 0x37, 0x38, 0x39, 0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x3F,
    ]

    private init(keyCode: UInt16, modifiers: UInt64) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public static func validated(keyCode: UInt16, rawModifiers: UInt64) -> HotkeyBinding? {
        let mods = rawModifiers & supportedModifierMask
        guard (mods & requiredModifierMask) != 0 else {
            return nil
        }
        guard keyCode != VirtualKey.escape else {
            return nil
        }
        guard !modifierOnlyKeyCodes.contains(keyCode) else {
            return nil
        }
        if keyCode == VirtualKey.q && mods == PublicModifierMask.maskCommand {
            return nil
        }
        return HotkeyBinding(keyCode: keyCode, modifiers: mods)
    }

    public func matches(keyCode: UInt16, rawModifiers: UInt64) -> Bool {
        self.keyCode == keyCode && (rawModifiers & Self.supportedModifierMask) == self.modifiers
    }

    public var displayString: String {
        var prefix = ""
        if (modifiers & PublicModifierMask.maskControl) != 0 { prefix += "⌃" }
        if (modifiers & PublicModifierMask.maskAlternate) != 0 { prefix += "⌥" }
        if (modifiers & PublicModifierMask.maskShift) != 0 { prefix += "⇧" }
        if (modifiers & PublicModifierMask.maskCommand) != 0 { prefix += "⌘" }
        return prefix + Self.keyName(for: keyCode)
    }

    private enum CodingKeys: String, CodingKey {
        case keyCode
        case modifiers
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let keyCode = try container.decode(UInt16.self, forKey: .keyCode)
        let rawModifiers = try container.decode(UInt64.self, forKey: .modifiers)
        guard let binding = Self.validated(keyCode: keyCode, rawModifiers: rawModifiers) else {
            throw DecodingError.dataCorruptedError(
                forKey: .modifiers,
                in: container,
                debugDescription: "Invalid HotkeyBinding (keyCode=\(keyCode), modifiers=\(rawModifiers))"
            )
        }
        self = binding
    }

    private static let keyNames: [UInt16: String] = [
        // Letters A-Z
        0x00: "A",
        0x0B: "B",
        0x08: "C",
        0x02: "D",
        0x0E: "E",
        0x03: "F",
        0x05: "G",
        0x04: "H",
        0x22: "I",
        0x26: "J",
        0x28: "K",
        0x25: "L",
        0x2E: "M",
        0x2D: "N",
        0x1F: "O",
        0x23: "P",
        0x0C: "Q",
        0x0F: "R",
        0x01: "S",
        0x11: "T",
        0x20: "U",
        0x09: "V",
        0x0D: "W",
        0x07: "X",
        0x10: "Y",
        0x06: "Z",

        // Digits 0-9
        0x1D: "0",
        0x12: "1",
        0x13: "2",
        0x14: "3",
        0x15: "4",
        0x17: "5",
        0x16: "6",
        0x1A: "7",
        0x1C: "8",
        0x19: "9",

        // Function keys F1-F12
        VirtualKey.f1: "F1",
        VirtualKey.f2: "F2",
        VirtualKey.f3: "F3",
        VirtualKey.f4: "F4",
        VirtualKey.f5: "F5",
        VirtualKey.f6: "F6",
        VirtualKey.f7: "F7",
        VirtualKey.f8: "F8",
        VirtualKey.f9: "F9",
        VirtualKey.f10: "F10",
        VirtualKey.f11: "F11",
        VirtualKey.f12: "F12",

        // Whitespace / editing / punctuation
        VirtualKey.space: "Space",
        0x24: "Return",
        0x30: "Tab",
        0x33: "Delete",
        0x1B: "-",
        0x18: "=",
        0x21: "[",
        0x1E: "]",
        0x2A: "\\",
        0x29: ";",
        0x27: "'",
        0x2B: ",",
        0x2F: ".",
        0x2C: "/",
        0x32: "`",
    ]

    private static func keyName(for keyCode: UInt16) -> String {
        keyNames[keyCode] ?? "Key(\(keyCode))"
    }
}

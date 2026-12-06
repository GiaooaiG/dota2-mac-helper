import Foundation

public struct ShortcutBlockerState: Sendable {
    public private(set) var swallowedKeyCodes: Set<UInt16> = []

    public init() {}

    public mutating func shouldSwallowKeyDown(
        keyCode: UInt16,
        flags: UInt64,
        blockCmdQW: Bool,
        blockCmdHM: Bool = false,
        blockCmdSpace: Bool = false
    ) -> Bool {
        let hasCommand = (flags & PublicModifierMask.maskCommand) != 0
        guard hasCommand else { return false }

        let matched =
            (blockCmdQW && (keyCode == VirtualKey.q || keyCode == VirtualKey.w)) ||
            (blockCmdHM && (keyCode == VirtualKey.h || keyCode == VirtualKey.m)) ||
            (blockCmdSpace && keyCode == VirtualKey.space)

        guard matched else { return false }

        swallowedKeyCodes.insert(keyCode)
        return true
    }

    public mutating func shouldSwallowKeyUp(keyCode: UInt16) -> Bool {
        swallowedKeyCodes.remove(keyCode) != nil
    }

    public mutating func clear(keyCodes: [UInt16]) {
        for keyCode in keyCodes {
            swallowedKeyCodes.remove(keyCode)
        }
    }

    public mutating func reset() {
        swallowedKeyCodes.removeAll()
    }
}

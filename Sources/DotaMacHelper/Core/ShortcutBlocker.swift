import Foundation

public struct ShortcutBlockerState: Sendable {
    public private(set) var swallowedKeyCodes: Set<UInt16> = []

    public init() {}

    public mutating func shouldSwallowKeyDown(keyCode: UInt16, flags: UInt64, blockCmdQW: Bool) -> Bool {
        guard blockCmdQW else { return false }
        let hasCommand = (flags & PublicModifierMask.maskCommand) != 0
        guard hasCommand && (keyCode == VirtualKey.q || keyCode == VirtualKey.w) else {
            return false
        }
        swallowedKeyCodes.insert(keyCode)
        return true
    }

    public mutating func shouldSwallowKeyUp(keyCode: UInt16) -> Bool {
        swallowedKeyCodes.remove(keyCode) != nil
    }

    public mutating func reset() {
        swallowedKeyCodes.removeAll()
    }
}

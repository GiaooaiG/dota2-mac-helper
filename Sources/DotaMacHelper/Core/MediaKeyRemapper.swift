import Foundation

public enum MediaKeyAction: Equatable, Sendable {
    case passThrough
    case swallow
    case emitFKey(keyCode: UInt16, isDown: Bool)
}

/// NX_KEYTYPE 常量（IOKit/hidsystem/ev_keymap.h）
public enum NXMediaKey: Sendable {
    public static let soundUp: Int32 = 0
    public static let soundDown: Int32 = 1
    public static let brightnessUp: Int32 = 2
    public static let brightnessDown: Int32 = 3
    public static let missionControl: Int32 = 5
    public static let launchpad: Int32 = 6
    public static let mute: Int32 = 7
    public static let play: Int32 = 16
    public static let next: Int32 = 17
    public static let previous: Int32 = 18
    public static let illuminationUp: Int32 = 21
    public static let illuminationDown: Int32 = 22
}

public struct MediaKeyRemapperState: Sendable {
    public static let mediaToFKey: [Int32: UInt16] = [
        NXMediaKey.brightnessDown: VirtualKey.f1,
        NXMediaKey.brightnessUp: VirtualKey.f2,
        NXMediaKey.missionControl: VirtualKey.f3,
        NXMediaKey.launchpad: VirtualKey.f4,
        NXMediaKey.illuminationDown: VirtualKey.f5,
        NXMediaKey.illuminationUp: VirtualKey.f6,
        NXMediaKey.previous: VirtualKey.f7,
        NXMediaKey.play: VirtualKey.f8,
        NXMediaKey.next: VirtualKey.f9,
        NXMediaKey.mute: VirtualKey.f10,
        NXMediaKey.soundDown: VirtualKey.f11,
        NXMediaKey.soundUp: VirtualKey.f12,
    ]

    public private(set) var activeMediaFKeys: [Int32: UInt16] = [:]
    public private(set) var activeSpecialFKeys: [UInt16: UInt16] = [:]

    public var hasHeldFKeys: Bool {
        !activeMediaFKeys.isEmpty || !activeSpecialFKeys.isEmpty
    }

    public init() {}

    public mutating func handleMediaKey(subtype: Int16, data1: Int, enabled: Bool) -> MediaKeyAction {
        guard enabled, subtype == 8 else { return .passThrough }

        let keyType = Int32(truncatingIfNeeded: (UInt(bitPattern: data1) & 0xFFFF_0000) >> 16)
        guard let fKeyCode = Self.mediaToFKey[keyType] else {
            return .passThrough
        }

        let keyFlags = data1 & 0x0000_FFFF
        let keyState = (keyFlags & 0xFF00) >> 8
        let isRepeat = (keyFlags & 0x1) != 0

        switch keyState {
        case 0x0A:
            if isRepeat {
                return .swallow
            }
            activeMediaFKeys[keyType] = fKeyCode
            return .emitFKey(keyCode: fKeyCode, isDown: true)
        case 0x0B:
            activeMediaFKeys.removeValue(forKey: keyType)
            return .emitFKey(keyCode: fKeyCode, isDown: false)
        default:
            return .passThrough
        }
    }

    public mutating func handleSpecialKey(keyCode: UInt16, isDown: Bool, enabled: Bool) -> UInt16? {
        if isDown {
            guard enabled, let fKey = Self.specialKeyCodeToFKey(keyCode) else { return nil }
            activeSpecialFKeys[keyCode] = fKey
            return fKey
        } else {
            return activeSpecialFKeys.removeValue(forKey: keyCode)
        }
    }

    public static func specialKeyCodeToFKey(_ keyCode: UInt16) -> UInt16? {
        switch keyCode {
        case VirtualKey.missionControl:
            return VirtualKey.f3
        case VirtualKey.launchpad:
            return VirtualKey.f4
        default:
            return nil
        }
    }

    public mutating func drainHeldFKeys() -> [UInt16] {
        let keys = Set(activeMediaFKeys.values).union(activeSpecialFKeys.values).sorted()
        activeMediaFKeys.removeAll()
        activeSpecialFKeys.removeAll()
        return keys
    }
}

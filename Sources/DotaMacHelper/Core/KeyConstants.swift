import Foundation

public enum PublicModifierMask: Sendable {
    public static let maskAlphaShift: UInt64 = 0x0001_0000
    public static let maskShift: UInt64 = 0x0002_0000
    public static let maskControl: UInt64 = 0x0004_0000
    public static let maskAlternate: UInt64 = 0x0008_0000
    public static let maskCommand: UInt64 = 0x0010_0000
    public static let publicModifierMask: UInt64 = 0xFFFF_0000
}

public enum DeviceSideMask: Sendable {
    public static let leftCommand: UInt64 = 0x08
    public static let rightCommand: UInt64 = 0x10
    public static let leftOption: UInt64 = 0x20
    public static let rightOption: UInt64 = 0x40
    public static let allCmdOptSides: UInt64 = 0x78
}

public enum VirtualKey: Sendable {
    public static let q: UInt16 = 0x0C
    public static let w: UInt16 = 0x0D
    public static let h: UInt16 = 0x04
    public static let m: UInt16 = 0x2E
    public static let space: UInt16 = 0x31
    public static let escape: UInt16 = 0x35

    public static let leftCommand: UInt16 = 0x37
    public static let rightCommand: UInt16 = 0x36
    public static let leftOption: UInt16 = 0x3A
    public static let rightOption: UInt16 = 0x3D

    public static let f1: UInt16 = 0x7A
    public static let f2: UInt16 = 0x78
    public static let f3: UInt16 = 0x63
    public static let f4: UInt16 = 0x76
    public static let f5: UInt16 = 0x60
    public static let f6: UInt16 = 0x61
    public static let f7: UInt16 = 0x62
    public static let f8: UInt16 = 0x64
    public static let f9: UInt16 = 0x65
    public static let f10: UInt16 = 0x6D
    public static let f11: UInt16 = 0x67
    public static let f12: UInt16 = 0x6F

    public static let missionControl: UInt16 = 0xA0
    public static let launchpad: UInt16 = 0x83
}

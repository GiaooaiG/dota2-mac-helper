import Foundation

public enum ModifierRemapper: Sendable {
    /// 根据左右两侧互换开关重写修饰键 flags：
    /// - 存在设备侧位 bit 时，按侧位交换并从所有侧位精确重算 public Command / Option 位；
    /// - 无侧位 bit（如合成事件）时，仅在左右两侧同时开启互换时互换 public Command / Option 位。
    public static func swapFlags(_ rawFlags: UInt64, swapLeft: Bool, swapRight: Bool) -> UInt64 {
        guard swapLeft || swapRight else { return rawFlags }

        var newRaw = rawFlags

        if (rawFlags & DeviceSideMask.allCmdOptSides) != 0 {
            if swapLeft {
                let leftCmd = (newRaw & DeviceSideMask.leftCommand) != 0
                let leftOpt = (newRaw & DeviceSideMask.leftOption) != 0
                if leftCmd != leftOpt {
                    newRaw ^= DeviceSideMask.leftCommand ^ DeviceSideMask.leftOption
                }
            }

            if swapRight {
                let rightCmd = (newRaw & DeviceSideMask.rightCommand) != 0
                let rightOpt = (newRaw & DeviceSideMask.rightOption) != 0
                if rightCmd != rightOpt {
                    newRaw ^= DeviceSideMask.rightCommand ^ DeviceSideMask.rightOption
                }
            }

            let hasCommand = (newRaw & (DeviceSideMask.leftCommand | DeviceSideMask.rightCommand)) != 0
            let hasOption = (newRaw & (DeviceSideMask.leftOption | DeviceSideMask.rightOption)) != 0

            if hasCommand {
                newRaw |= PublicModifierMask.maskCommand
            } else {
                newRaw &= ~PublicModifierMask.maskCommand
            }

            if hasOption {
                newRaw |= PublicModifierMask.maskAlternate
            } else {
                newRaw &= ~PublicModifierMask.maskAlternate
            }

            return newRaw
        }

        if swapLeft && swapRight {
            let hasCmd = (rawFlags & PublicModifierMask.maskCommand) != 0
            let hasOpt = (rawFlags & PublicModifierMask.maskAlternate) != 0
            if hasCmd != hasOpt {
                newRaw ^= PublicModifierMask.maskCommand ^ PublicModifierMask.maskAlternate
            }
        }

        return newRaw
    }

    /// 清除指定合成修饰键对应的设备侧位，并依据剩余侧位重算 public Command / Option 标志。
    public static func clearModifierFlag(for keyCode: UInt16, in rawFlags: UInt64) -> UInt64 {
        let sideMask: UInt64
        switch keyCode {
        case VirtualKey.leftCommand:
            sideMask = DeviceSideMask.leftCommand
        case VirtualKey.rightCommand:
            sideMask = DeviceSideMask.rightCommand
        case VirtualKey.leftOption:
            sideMask = DeviceSideMask.leftOption
        case VirtualKey.rightOption:
            sideMask = DeviceSideMask.rightOption
        default:
            return rawFlags
        }

        var newRaw = rawFlags & ~sideMask
        let hasCommand = (newRaw & (DeviceSideMask.leftCommand | DeviceSideMask.rightCommand)) != 0
        let hasOption = (newRaw & (DeviceSideMask.leftOption | DeviceSideMask.rightOption)) != 0

        if hasCommand {
            newRaw |= PublicModifierMask.maskCommand
        } else {
            newRaw &= ~PublicModifierMask.maskCommand
        }

        if hasOption {
            newRaw |= PublicModifierMask.maskAlternate
        } else {
            newRaw &= ~PublicModifierMask.maskAlternate
        }

        return newRaw
    }
}

public enum FlagsChangedAction: Equatable, Sendable {
    case synthesize(dstKey: UInt16, isDown: Bool, flags: UInt64)
    case rewriteFlags(UInt64)
    case passThrough
}

public struct ModifierRemapState: Sendable {
    public private(set) var activeSyntheticModifiers: Set<UInt16> = []

    public init() {}

    public mutating func handleFlagsChanged(
        keyCode: UInt16,
        rawFlags: UInt64,
        swapLeft: Bool,
        swapRight: Bool
    ) -> FlagsChangedAction {
        if swapLeft {
            switch keyCode {
            case VirtualKey.leftCommand:
                return synthesizeSwap(
                    dstKey: VirtualKey.leftOption,
                    srcSide: DeviceSideMask.leftCommand,
                    rawFlags: rawFlags,
                    swapLeft: swapLeft,
                    swapRight: swapRight
                )
            case VirtualKey.leftOption:
                return synthesizeSwap(
                    dstKey: VirtualKey.leftCommand,
                    srcSide: DeviceSideMask.leftOption,
                    rawFlags: rawFlags,
                    swapLeft: swapLeft,
                    swapRight: swapRight
                )
            default:
                break
            }
        }

        if swapRight {
            switch keyCode {
            case VirtualKey.rightCommand:
                return synthesizeSwap(
                    dstKey: VirtualKey.rightOption,
                    srcSide: DeviceSideMask.rightCommand,
                    rawFlags: rawFlags,
                    swapLeft: swapLeft,
                    swapRight: swapRight
                )
            case VirtualKey.rightOption:
                return synthesizeSwap(
                    dstKey: VirtualKey.rightCommand,
                    srcSide: DeviceSideMask.rightOption,
                    rawFlags: rawFlags,
                    swapLeft: swapLeft,
                    swapRight: swapRight
                )
            default:
                break
            }
        }

        let newFlags = ModifierRemapper.swapFlags(rawFlags, swapLeft: swapLeft, swapRight: swapRight)
        return newFlags != rawFlags ? .rewriteFlags(newFlags) : .passThrough
    }

    private mutating func synthesizeSwap(
        dstKey: UInt16,
        srcSide: UInt64,
        rawFlags: UInt64,
        swapLeft: Bool,
        swapRight: Bool
    ) -> FlagsChangedAction {
        let isDown = (rawFlags & srcSide) != 0
        let newFlags = ModifierRemapper.swapFlags(rawFlags, swapLeft: swapLeft, swapRight: swapRight)

        if isDown {
            activeSyntheticModifiers.insert(dstKey)
        } else {
            activeSyntheticModifiers.remove(dstKey)
        }

        return .synthesize(dstKey: dstKey, isDown: isDown, flags: newFlags)
    }

    public mutating func drainStuckModifiers(left: Bool, right: Bool) -> [UInt16] {
        guard left || right else { return [] }
        if left && right {
            let keys = activeSyntheticModifiers.sorted()
            activeSyntheticModifiers.removeAll()
            return keys
        }

        let targetKeys: [UInt16] = left
            ? [VirtualKey.leftCommand, VirtualKey.leftOption]
            : [VirtualKey.rightCommand, VirtualKey.rightOption]

        var drained: [UInt16] = []
        for key in targetKeys where activeSyntheticModifiers.remove(key) != nil {
            drained.append(key)
        }
        return drained.sorted()
    }

    public mutating func drainStuckModifiers() -> [UInt16] {
        drainStuckModifiers(left: true, right: true)
    }
}

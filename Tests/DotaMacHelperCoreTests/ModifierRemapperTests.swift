import XCTest
#if canImport(DotaMacHelper)
@testable import DotaMacHelper
#else
@testable import DotaMacHelperCore
#endif

final class ModifierRemapperTests: XCTestCase {
    func testNoSwapReturnsOriginalFlags() {
        let flags = PublicModifierMask.maskCommand | DeviceSideMask.leftCommand | PublicModifierMask.maskShift
        XCTAssertEqual(ModifierRemapper.swapFlags(flags, swapLeft: false, swapRight: false), flags)
    }

    func testBothSidesSwapLeftCommandAndOption() {
        let leftCmdFlags = PublicModifierMask.maskCommand | DeviceSideMask.leftCommand
        XCTAssertEqual(
            ModifierRemapper.swapFlags(leftCmdFlags, swapLeft: true, swapRight: true),
            PublicModifierMask.maskAlternate | DeviceSideMask.leftOption
        )

        let leftOptFlags = PublicModifierMask.maskAlternate | DeviceSideMask.leftOption
        XCTAssertEqual(
            ModifierRemapper.swapFlags(leftOptFlags, swapLeft: true, swapRight: true),
            PublicModifierMask.maskCommand | DeviceSideMask.leftCommand
        )
    }

    func testBothSidesSwapRightCommandAndOption() {
        let rightCmdFlags = PublicModifierMask.maskCommand | DeviceSideMask.rightCommand
        XCTAssertEqual(
            ModifierRemapper.swapFlags(rightCmdFlags, swapLeft: true, swapRight: true),
            PublicModifierMask.maskAlternate | DeviceSideMask.rightOption
        )

        let rightOptFlags = PublicModifierMask.maskAlternate | DeviceSideMask.rightOption
        XCTAssertEqual(
            ModifierRemapper.swapFlags(rightOptFlags, swapLeft: true, swapRight: true),
            PublicModifierMask.maskCommand | DeviceSideMask.rightCommand
        )
    }

    func testLeftOnlySwapPreservesRightSide() {
        let rightCmdFlags = PublicModifierMask.maskCommand | DeviceSideMask.rightCommand
        XCTAssertEqual(
            ModifierRemapper.swapFlags(rightCmdFlags, swapLeft: true, swapRight: false),
            rightCmdFlags
        )

        let rightOptFlags = PublicModifierMask.maskAlternate | DeviceSideMask.rightOption
        XCTAssertEqual(
            ModifierRemapper.swapFlags(rightOptFlags, swapLeft: true, swapRight: false),
            rightOptFlags
        )

        let leftCmdFlags = PublicModifierMask.maskCommand | DeviceSideMask.leftCommand
        XCTAssertEqual(
            ModifierRemapper.swapFlags(leftCmdFlags, swapLeft: true, swapRight: false),
            PublicModifierMask.maskAlternate | DeviceSideMask.leftOption
        )
    }

    func testRightOnlySwapPreservesLeftSide() {
        let leftCmdFlags = PublicModifierMask.maskCommand | DeviceSideMask.leftCommand
        XCTAssertEqual(
            ModifierRemapper.swapFlags(leftCmdFlags, swapLeft: false, swapRight: true),
            leftCmdFlags
        )

        let leftOptFlags = PublicModifierMask.maskAlternate | DeviceSideMask.leftOption
        XCTAssertEqual(
            ModifierRemapper.swapFlags(leftOptFlags, swapLeft: false, swapRight: true),
            leftOptFlags
        )

        let rightCmdFlags = PublicModifierMask.maskCommand | DeviceSideMask.rightCommand
        XCTAssertEqual(
            ModifierRemapper.swapFlags(rightCmdFlags, swapLeft: false, swapRight: true),
            PublicModifierMask.maskAlternate | DeviceSideMask.rightOption
        )
    }

    func testSimultaneousModifiersPreserveActivePublicFlags() {
        // Left Cmd + Right Cmd with left-only swap -> Left Opt + Right Cmd => both Command and Option active
        let bothCmds = PublicModifierMask.maskCommand | DeviceSideMask.leftCommand | DeviceSideMask.rightCommand
        let expected = PublicModifierMask.maskCommand |
            PublicModifierMask.maskAlternate |
            DeviceSideMask.leftOption |
            DeviceSideMask.rightCommand
        XCTAssertEqual(ModifierRemapper.swapFlags(bothCmds, swapLeft: true, swapRight: false), expected)

        // Left Cmd + Left Opt both pressed simultaneously -> both remain set
        let leftBoth = PublicModifierMask.maskCommand |
            PublicModifierMask.maskAlternate |
            DeviceSideMask.leftCommand |
            DeviceSideMask.leftOption
        XCTAssertEqual(ModifierRemapper.swapFlags(leftBoth, swapLeft: true, swapRight: true), leftBoth)
    }

    func testSyntheticEventWithoutSideBits() {
        let cmdOnly = PublicModifierMask.maskCommand
        XCTAssertEqual(
            ModifierRemapper.swapFlags(cmdOnly, swapLeft: true, swapRight: true),
            PublicModifierMask.maskAlternate
        )

        // Single-side swap does not guess without side bits
        XCTAssertEqual(
            ModifierRemapper.swapFlags(cmdOnly, swapLeft: true, swapRight: false),
            cmdOnly
        )
        XCTAssertEqual(
            ModifierRemapper.swapFlags(cmdOnly, swapLeft: false, swapRight: true),
            cmdOnly
        )
    }

    func testFlagsChangedForShiftWhileSwappedCmdHeldRewritesFlags() {
        var state = ModifierRemapState()
        let shiftKeyCode: UInt16 = 0x38
        let rawFlags = PublicModifierMask.maskShift | PublicModifierMask.maskCommand | DeviceSideMask.leftCommand

        let action = state.handleFlagsChanged(
            keyCode: shiftKeyCode,
            rawFlags: rawFlags,
            swapLeft: true,
            swapRight: false
        )

        XCTAssertEqual(
            action,
            .rewriteFlags(PublicModifierMask.maskShift | PublicModifierMask.maskAlternate | DeviceSideMask.leftOption)
        )
        XCTAssertTrue(state.activeSyntheticModifiers.isEmpty)
    }

    func testFlagsChangedForNonSwappedSidePassesThroughWhenUnchanged() {
        var state = ModifierRemapState()
        let action = state.handleFlagsChanged(
            keyCode: VirtualKey.rightCommand,
            rawFlags: PublicModifierMask.maskCommand | DeviceSideMask.rightCommand,
            swapLeft: true,
            swapRight: false
        )
        XCTAssertEqual(action, .passThrough)
    }

    func testPressReleaseTrackingAndDrainStuckModifiers() {
        var state = ModifierRemapState()

        // Press Left Cmd -> synthetic Left Opt down
        let downLeft = state.handleFlagsChanged(
            keyCode: VirtualKey.leftCommand,
            rawFlags: PublicModifierMask.maskCommand | DeviceSideMask.leftCommand,
            swapLeft: true,
            swapRight: true
        )
        XCTAssertEqual(
            downLeft,
            .synthesize(
                dstKey: VirtualKey.leftOption,
                isDown: true,
                flags: PublicModifierMask.maskAlternate | DeviceSideMask.leftOption
            )
        )

        // Press Right Opt while Left Cmd still held -> synthetic Right Cmd down
        let downRight = state.handleFlagsChanged(
            keyCode: VirtualKey.rightOption,
            rawFlags: PublicModifierMask.maskCommand |
                PublicModifierMask.maskAlternate |
                DeviceSideMask.leftCommand |
                DeviceSideMask.rightOption,
            swapLeft: true,
            swapRight: true
        )
        XCTAssertEqual(
            downRight,
            .synthesize(
                dstKey: VirtualKey.rightCommand,
                isDown: true,
                flags: PublicModifierMask.maskCommand |
                    PublicModifierMask.maskAlternate |
                    DeviceSideMask.leftOption |
                    DeviceSideMask.rightCommand
            )
        )
        XCTAssertEqual(state.activeSyntheticModifiers, [VirtualKey.leftOption, VirtualKey.rightCommand])

        // Release Left Cmd while Right Opt remains held -> Right Command public flag remains active
        let upLeft = state.handleFlagsChanged(
            keyCode: VirtualKey.leftCommand,
            rawFlags: PublicModifierMask.maskAlternate | DeviceSideMask.rightOption,
            swapLeft: true,
            swapRight: true
        )
        XCTAssertEqual(
            upLeft,
            .synthesize(
                dstKey: VirtualKey.leftOption,
                isDown: false,
                flags: PublicModifierMask.maskCommand | DeviceSideMask.rightCommand
            )
        )
        XCTAssertEqual(state.activeSyntheticModifiers, [VirtualKey.rightCommand])

        // Drain stuck modifiers
        let drained = state.drainStuckModifiers()
        XCTAssertEqual(drained, [VirtualKey.rightCommand])
        XCTAssertTrue(state.activeSyntheticModifiers.isEmpty)
        XCTAssertEqual(state.drainStuckModifiers(), [])
    }

    func testDrainStuckModifiersReturnsSortedKeys() {
        var state = ModifierRemapState()
        _ = state.handleFlagsChanged(
            keyCode: VirtualKey.leftCommand,
            rawFlags: PublicModifierMask.maskCommand | DeviceSideMask.leftCommand,
            swapLeft: true,
            swapRight: true
        )
        _ = state.handleFlagsChanged(
            keyCode: VirtualKey.rightOption,
            rawFlags: PublicModifierMask.maskCommand |
                PublicModifierMask.maskAlternate |
                DeviceSideMask.leftCommand |
                DeviceSideMask.rightOption,
            swapLeft: true,
            swapRight: true
        )

        let drained = state.drainStuckModifiers()
        XCTAssertEqual(drained, [VirtualKey.rightCommand, VirtualKey.leftOption].sorted())
        XCTAssertTrue(state.activeSyntheticModifiers.isEmpty)
    }

    func testSelectiveDrainStuckModifiersLeftOnlyPreservesRightSide() {
        var state = ModifierRemapState()
        _ = state.handleFlagsChanged(
            keyCode: VirtualKey.leftCommand,
            rawFlags: PublicModifierMask.maskCommand | DeviceSideMask.leftCommand,
            swapLeft: true,
            swapRight: true
        )
        _ = state.handleFlagsChanged(
            keyCode: VirtualKey.rightOption,
            rawFlags: PublicModifierMask.maskCommand |
                PublicModifierMask.maskAlternate |
                DeviceSideMask.leftCommand |
                DeviceSideMask.rightOption,
            swapLeft: true,
            swapRight: true
        )

        let leftDrained = state.drainStuckModifiers(left: true, right: false)
        XCTAssertEqual(leftDrained, [VirtualKey.leftOption])
        XCTAssertEqual(state.activeSyntheticModifiers, [VirtualKey.rightCommand])
    }

    func testSelectiveDrainStuckModifiersRightOnlyPreservesLeftSide() {
        var state = ModifierRemapState()
        _ = state.handleFlagsChanged(
            keyCode: VirtualKey.leftOption,
            rawFlags: PublicModifierMask.maskAlternate | DeviceSideMask.leftOption,
            swapLeft: true,
            swapRight: true
        )
        _ = state.handleFlagsChanged(
            keyCode: VirtualKey.rightCommand,
            rawFlags: PublicModifierMask.maskCommand |
                PublicModifierMask.maskAlternate |
                DeviceSideMask.leftOption |
                DeviceSideMask.rightCommand,
            swapLeft: true,
            swapRight: true
        )

        let rightDrained = state.drainStuckModifiers(left: false, right: true)
        XCTAssertEqual(rightDrained, [VirtualKey.rightOption])
        XCTAssertEqual(state.activeSyntheticModifiers, [VirtualKey.leftCommand])
    }

    func testSelectiveDrainStuckModifiersFalseFalseIsNoOp() {
        var state = ModifierRemapState()
        _ = state.handleFlagsChanged(
            keyCode: VirtualKey.leftCommand,
            rawFlags: PublicModifierMask.maskCommand | DeviceSideMask.leftCommand,
            swapLeft: true,
            swapRight: true
        )

        XCTAssertEqual(state.drainStuckModifiers(left: false, right: false), [])
        XCTAssertEqual(state.activeSyntheticModifiers, [VirtualKey.leftOption])
    }

    func testClearModifierFlagPreservesOppositeSideAndNonCmdOptFlags() {
        let flags = PublicModifierMask.maskShift |
            PublicModifierMask.maskCommand |
            PublicModifierMask.maskAlternate |
            DeviceSideMask.leftCommand |
            DeviceSideMask.rightOption

        let afterClearingLeftCmd = ModifierRemapper.clearModifierFlag(
            for: VirtualKey.leftCommand,
            in: flags
        )
        XCTAssertEqual(
            afterClearingLeftCmd,
            PublicModifierMask.maskShift |
                PublicModifierMask.maskAlternate |
                DeviceSideMask.rightOption
        )

        let afterClearingRightOpt = ModifierRemapper.clearModifierFlag(
            for: VirtualKey.rightOption,
            in: afterClearingLeftCmd
        )
        XCTAssertEqual(afterClearingRightOpt, PublicModifierMask.maskShift)
    }
}

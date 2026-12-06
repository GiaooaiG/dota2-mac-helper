import XCTest
#if canImport(DotaMacHelper)
@testable import DotaMacHelper
#else
@testable import DotaMacHelperCore
#endif

final class ShortcutBlockerTests: XCTestCase {
    func testSwallowsCmdQKeyDownAndPairedKeyUpEvenAfterCmdReleased() {
        var blocker = ShortcutBlockerState()

        XCTAssertTrue(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.q,
                flags: PublicModifierMask.maskCommand,
                blockCmdQW: true
            )
        )
        XCTAssertEqual(blocker.swallowedKeyCodes, [VirtualKey.q])

        // Even if Command was released before Q keyUp, paired keyUp must still be swallowed
        XCTAssertTrue(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.q))
        XCTAssertTrue(blocker.swallowedKeyCodes.isEmpty)

        // Subsequent normal Q keyUp passes through
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.q))
    }

    func testSwallowsCmdWKeyDownAndPairedKeyUp() {
        var blocker = ShortcutBlockerState()

        XCTAssertTrue(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.w,
                flags: PublicModifierMask.maskCommand | PublicModifierMask.maskShift,
                blockCmdQW: true
            )
        )
        XCTAssertTrue(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.w))
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.w))
    }

    func testRepeatedCmdQKeyDownsFollowedBySingleKeyUp() {
        var blocker = ShortcutBlockerState()

        XCTAssertTrue(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.q,
                flags: PublicModifierMask.maskCommand,
                blockCmdQW: true
            )
        )
        XCTAssertTrue(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.q,
                flags: PublicModifierMask.maskCommand,
                blockCmdQW: true
            )
        )
        XCTAssertTrue(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.q))
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.q))
    }

    func testNonCommandQAndWPassThrough() {
        var blocker = ShortcutBlockerState()
        let otherModifiers: [UInt64] = [
            0,
            PublicModifierMask.maskAlternate,
            PublicModifierMask.maskShift,
            PublicModifierMask.maskControl,
        ]

        for flags in otherModifiers {
            XCTAssertFalse(blocker.shouldSwallowKeyDown(keyCode: VirtualKey.q, flags: flags, blockCmdQW: true))
            XCTAssertFalse(blocker.shouldSwallowKeyDown(keyCode: VirtualKey.w, flags: flags, blockCmdQW: true))
        }
        XCTAssertTrue(blocker.swallowedKeyCodes.isEmpty)
    }

    func testCommandWithOtherKeysPassesThrough() {
        var blocker = ShortcutBlockerState()

        for key in [VirtualKey.h, VirtualKey.m, VirtualKey.space] {
            XCTAssertFalse(
                blocker.shouldSwallowKeyDown(
                    keyCode: key,
                    flags: PublicModifierMask.maskCommand,
                    blockCmdQW: true
                )
            )
            XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: key))
        }
    }

    func testDisabledBlockCmdQWPassesThrough() {
        var blocker = ShortcutBlockerState()

        XCTAssertFalse(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.q,
                flags: PublicModifierMask.maskCommand,
                blockCmdQW: false
            )
        )
        XCTAssertFalse(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.w,
                flags: PublicModifierMask.maskCommand,
                blockCmdQW: false
            )
        )
        XCTAssertTrue(blocker.swallowedKeyCodes.isEmpty)
    }

    func testResetClearsSwallowedKeyCodes() {
        var blocker = ShortcutBlockerState()

        XCTAssertTrue(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.q,
                flags: PublicModifierMask.maskCommand,
                blockCmdQW: true
            )
        )
        blocker.reset()

        XCTAssertTrue(blocker.swallowedKeyCodes.isEmpty)
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.q))
    }

    func testSwallowsCmdHAndCmdMKeyDownAndPairedKeyUp() {
        var blocker = ShortcutBlockerState()

        XCTAssertTrue(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.h,
                flags: PublicModifierMask.maskCommand,
                blockCmdQW: false,
                blockCmdHM: true
            )
        )
        XCTAssertTrue(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.m,
                flags: PublicModifierMask.maskCommand | PublicModifierMask.maskShift,
                blockCmdQW: false,
                blockCmdHM: true
            )
        )
        XCTAssertEqual(blocker.swallowedKeyCodes, [VirtualKey.h, VirtualKey.m])

        XCTAssertTrue(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.h))
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.h))
        XCTAssertTrue(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.m))
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.m))
        XCTAssertTrue(blocker.swallowedKeyCodes.isEmpty)
    }

    func testSwallowsCmdSpaceKeyDownAndPairedKeyUp() {
        var blocker = ShortcutBlockerState()

        XCTAssertTrue(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.space,
                flags: PublicModifierMask.maskCommand,
                blockCmdQW: false,
                blockCmdHM: false,
                blockCmdSpace: true
            )
        )
        XCTAssertEqual(blocker.swallowedKeyCodes, [VirtualKey.space])

        XCTAssertTrue(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.space))
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.space))
        XCTAssertTrue(blocker.swallowedKeyCodes.isEmpty)
    }

    func testDisabledCmdHMAndCmdSpacePassThrough() {
        var blocker = ShortcutBlockerState()

        for key in [VirtualKey.h, VirtualKey.m, VirtualKey.space] {
            XCTAssertFalse(
                blocker.shouldSwallowKeyDown(
                    keyCode: key,
                    flags: PublicModifierMask.maskCommand,
                    blockCmdQW: true,
                    blockCmdHM: false,
                    blockCmdSpace: false
                )
            )
        }
        XCTAssertTrue(blocker.swallowedKeyCodes.isEmpty)
    }

    func testNonCommandHMAndSpacePassThrough() {
        var blocker = ShortcutBlockerState()
        let otherModifiers: [UInt64] = [
            0,
            PublicModifierMask.maskAlternate,
            PublicModifierMask.maskShift,
            PublicModifierMask.maskControl,
        ]

        for flags in otherModifiers {
            for key in [VirtualKey.h, VirtualKey.m, VirtualKey.space] {
                XCTAssertFalse(
                    blocker.shouldSwallowKeyDown(
                        keyCode: key,
                        flags: flags,
                        blockCmdQW: true,
                        blockCmdHM: true,
                        blockCmdSpace: true
                    )
                )
            }
        }
        XCTAssertTrue(blocker.swallowedKeyCodes.isEmpty)
    }

    func testUnrelatedCommandKeysPassThroughWhenAllShortcutBlocksEnabled() {
        var blocker = ShortcutBlockerState()
        let keyCodeA: UInt16 = 0x00

        XCTAssertFalse(
            blocker.shouldSwallowKeyDown(
                keyCode: keyCodeA,
                flags: PublicModifierMask.maskCommand,
                blockCmdQW: true,
                blockCmdHM: true,
                blockCmdSpace: true
            )
        )
        XCTAssertTrue(blocker.swallowedKeyCodes.isEmpty)
    }

    func testClearKeyCodesClearsOnlySpecifiedGroup() {
        var blocker = ShortcutBlockerState()

        for key in [VirtualKey.q, VirtualKey.w, VirtualKey.h, VirtualKey.m, VirtualKey.space] {
            XCTAssertTrue(
                blocker.shouldSwallowKeyDown(
                    keyCode: key,
                    flags: PublicModifierMask.maskCommand,
                    blockCmdQW: true,
                    blockCmdHM: true,
                    blockCmdSpace: true
                )
            )
        }

        blocker.clear(keyCodes: [VirtualKey.h, VirtualKey.m])
        XCTAssertEqual(blocker.swallowedKeyCodes, [VirtualKey.q, VirtualKey.w, VirtualKey.space])
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.h))
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.m))
        XCTAssertTrue(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.space))

        // Re-press Space, then clear Cmd+Q/W only
        XCTAssertTrue(
            blocker.shouldSwallowKeyDown(
                keyCode: VirtualKey.space,
                flags: PublicModifierMask.maskCommand,
                blockCmdQW: true,
                blockCmdHM: false,
                blockCmdSpace: true
            )
        )
        blocker.clear(keyCodes: [VirtualKey.q, VirtualKey.w])
        XCTAssertEqual(blocker.swallowedKeyCodes, [VirtualKey.space])
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.q))
        XCTAssertFalse(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.w))
        XCTAssertTrue(blocker.shouldSwallowKeyUp(keyCode: VirtualKey.space))
    }
}

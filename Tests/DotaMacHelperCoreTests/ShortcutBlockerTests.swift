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
}

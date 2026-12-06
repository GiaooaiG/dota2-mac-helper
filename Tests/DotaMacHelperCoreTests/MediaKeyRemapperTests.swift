import XCTest
#if canImport(DotaMacHelper)
@testable import DotaMacHelper
#else
@testable import DotaMacHelperCore
#endif

final class MediaKeyRemapperTests: XCTestCase {
    private func makeMediaData1(keyType: Int32, keyState: Int, isRepeat: Bool = false) -> Int {
        let typeBits = Int(keyType) << 16
        let stateBits = (keyState & 0xFF) << 8
        let repeatBit = isRepeat ? 1 : 0
        return typeBits | stateBits | repeatBit
    }

    func testDisabledPassesThrough() {
        var state = MediaKeyRemapperState()
        let down = makeMediaData1(keyType: NXMediaKey.brightnessDown, keyState: 0x0A)
        let up = makeMediaData1(keyType: NXMediaKey.brightnessDown, keyState: 0x0B)

        XCTAssertEqual(state.handleMediaKey(subtype: 8, data1: down, enabled: false), .passThrough)
        XCTAssertEqual(state.handleMediaKey(subtype: 8, data1: up, enabled: false), .passThrough)
        XCTAssertTrue(state.activeMediaFKeys.isEmpty)
    }

    func testNonMediaSubtypePassesThrough() {
        var state = MediaKeyRemapperState()
        let down = makeMediaData1(keyType: NXMediaKey.brightnessDown, keyState: 0x0A)

        XCTAssertEqual(state.handleMediaKey(subtype: 7, data1: down, enabled: true), .passThrough)
        XCTAssertTrue(state.activeMediaFKeys.isEmpty)
    }

    func testUnmappedMediaKeyDownAndUpPassThrough() {
        var state = MediaKeyRemapperState()
        let unmappedType: Int32 = 99
        let down = makeMediaData1(keyType: unmappedType, keyState: 0x0A)
        let up = makeMediaData1(keyType: unmappedType, keyState: 0x0B)

        XCTAssertEqual(state.handleMediaKey(subtype: 8, data1: down, enabled: true), .passThrough)
        XCTAssertEqual(state.handleMediaKey(subtype: 8, data1: up, enabled: true), .passThrough)
    }

    func testMappedMediaKeyDownRepeatUpLifecycle() {
        var state = MediaKeyRemapperState()
        let down = makeMediaData1(keyType: NXMediaKey.brightnessDown, keyState: 0x0A)
        let repeatEvt = makeMediaData1(keyType: NXMediaKey.brightnessDown, keyState: 0x0A, isRepeat: true)
        let up = makeMediaData1(keyType: NXMediaKey.brightnessDown, keyState: 0x0B)

        XCTAssertEqual(
            state.handleMediaKey(subtype: 8, data1: down, enabled: true),
            .emitFKey(keyCode: VirtualKey.f1, isDown: true)
        )
        XCTAssertEqual(state.activeMediaFKeys[NXMediaKey.brightnessDown], VirtualKey.f1)

        XCTAssertEqual(state.handleMediaKey(subtype: 8, data1: repeatEvt, enabled: true), .swallow)
        XCTAssertEqual(state.activeMediaFKeys[NXMediaKey.brightnessDown], VirtualKey.f1)

        XCTAssertEqual(
            state.handleMediaKey(subtype: 8, data1: up, enabled: true),
            .emitFKey(keyCode: VirtualKey.f1, isDown: false)
        )
        XCTAssertTrue(state.activeMediaFKeys.isEmpty)
    }

    func testUnknownKeyStatePassesThrough() {
        var state = MediaKeyRemapperState()
        let other = makeMediaData1(keyType: NXMediaKey.play, keyState: 0x0C)

        XCTAssertEqual(state.handleMediaKey(subtype: 8, data1: other, enabled: true), .passThrough)
    }

    func testAllTwelveMediaKeysMapToExpectedFKeys() {
        let expected: [(Int32, UInt16)] = [
            (NXMediaKey.brightnessDown, VirtualKey.f1),
            (NXMediaKey.brightnessUp, VirtualKey.f2),
            (NXMediaKey.missionControl, VirtualKey.f3),
            (NXMediaKey.launchpad, VirtualKey.f4),
            (NXMediaKey.illuminationDown, VirtualKey.f5),
            (NXMediaKey.illuminationUp, VirtualKey.f6),
            (NXMediaKey.previous, VirtualKey.f7),
            (NXMediaKey.play, VirtualKey.f8),
            (NXMediaKey.next, VirtualKey.f9),
            (NXMediaKey.mute, VirtualKey.f10),
            (NXMediaKey.soundDown, VirtualKey.f11),
            (NXMediaKey.soundUp, VirtualKey.f12),
        ]

        var state = MediaKeyRemapperState()
        for (mediaType, fKey) in expected {
            let down = makeMediaData1(keyType: mediaType, keyState: 0x0A)
            XCTAssertEqual(
                state.handleMediaKey(subtype: 8, data1: down, enabled: true),
                .emitFKey(keyCode: fKey, isDown: true)
            )
        }
    }

    func testSpecialKeyCodeToFKey() {
        XCTAssertEqual(MediaKeyRemapperState.specialKeyCodeToFKey(VirtualKey.missionControl), VirtualKey.f3)
        XCTAssertEqual(MediaKeyRemapperState.specialKeyCodeToFKey(VirtualKey.launchpad), VirtualKey.f4)
        XCTAssertNil(MediaKeyRemapperState.specialKeyCodeToFKey(VirtualKey.q))
        XCTAssertNil(MediaKeyRemapperState.specialKeyCodeToFKey(VirtualKey.f3))
    }

    func testDrainHeldFKeysReturnsSortedAndEmpties() {
        var state = MediaKeyRemapperState()
        _ = state.handleMediaKey(
            subtype: 8,
            data1: makeMediaData1(keyType: NXMediaKey.brightnessDown, keyState: 0x0A),
            enabled: true
        )
        _ = state.handleMediaKey(
            subtype: 8,
            data1: makeMediaData1(keyType: NXMediaKey.soundUp, keyState: 0x0A),
            enabled: true
        )

        let drained = state.drainHeldFKeys()
        XCTAssertEqual(drained, [VirtualKey.f12, VirtualKey.f1].sorted())
        XCTAssertTrue(state.activeMediaFKeys.isEmpty)
        XCTAssertFalse(state.hasHeldFKeys)
        XCTAssertEqual(state.drainHeldFKeys(), [])
    }

    func testHandleSpecialKeyPressAndReleaseWhileEnabled() {
        var state = MediaKeyRemapperState()

        XCTAssertEqual(
            state.handleSpecialKey(keyCode: VirtualKey.missionControl, isDown: true, enabled: true),
            VirtualKey.f3
        )
        XCTAssertTrue(state.hasHeldFKeys)
        XCTAssertEqual(state.activeSpecialFKeys[VirtualKey.missionControl], VirtualKey.f3)

        XCTAssertEqual(
            state.handleSpecialKey(keyCode: VirtualKey.missionControl, isDown: false, enabled: true),
            VirtualKey.f3
        )
        XCTAssertFalse(state.hasHeldFKeys)
        XCTAssertTrue(state.activeSpecialFKeys.isEmpty)
    }

    func testHandleSpecialKeyPressedEnabledThenDisabledMidHoldStillReleasesFKey() {
        var state = MediaKeyRemapperState()

        XCTAssertEqual(
            state.handleSpecialKey(keyCode: VirtualKey.launchpad, isDown: true, enabled: true),
            VirtualKey.f4
        )
        // Feature toggled off mid-hold before release (if not yet drained)
        XCTAssertEqual(
            state.handleSpecialKey(keyCode: VirtualKey.launchpad, isDown: false, enabled: false),
            VirtualKey.f4
        )
        XCTAssertFalse(state.hasHeldFKeys)
    }

    func testHandleSpecialKeyPressedDisabledThenEnabledMidHoldDoesNotEmitSpuriousRelease() {
        var state = MediaKeyRemapperState()

        XCTAssertNil(
            state.handleSpecialKey(keyCode: VirtualKey.missionControl, isDown: true, enabled: false)
        )
        XCTAssertFalse(state.hasHeldFKeys)

        // Feature toggled on mid-hold before release -> must not emit spurious F3 keyUp
        XCTAssertNil(
            state.handleSpecialKey(keyCode: VirtualKey.missionControl, isDown: false, enabled: true)
        )
        XCTAssertFalse(state.hasHeldFKeys)
    }

    func testHandleSpecialKeyIgnoresNonSpecialKeys() {
        var state = MediaKeyRemapperState()
        XCTAssertNil(state.handleSpecialKey(keyCode: VirtualKey.q, isDown: true, enabled: true))
        XCTAssertNil(state.handleSpecialKey(keyCode: VirtualKey.q, isDown: false, enabled: true))
        XCTAssertFalse(state.hasHeldFKeys)
    }

    func testDrainHeldFKeysDrainsAndDeduplicatesMediaAndSpecialFKeys() {
        var state = MediaKeyRemapperState()

        // Hold F3 via media channel AND F3 via special keycode, plus F4 via special keycode and F1 via media
        _ = state.handleMediaKey(
            subtype: 8,
            data1: makeMediaData1(keyType: NXMediaKey.missionControl, keyState: 0x0A),
            enabled: true
        )
        _ = state.handleMediaKey(
            subtype: 8,
            data1: makeMediaData1(keyType: NXMediaKey.brightnessDown, keyState: 0x0A),
            enabled: true
        )
        _ = state.handleSpecialKey(keyCode: VirtualKey.missionControl, isDown: true, enabled: true)
        _ = state.handleSpecialKey(keyCode: VirtualKey.launchpad, isDown: true, enabled: true)

        XCTAssertTrue(state.hasHeldFKeys)
        let drained = state.drainHeldFKeys()
        XCTAssertEqual(drained, [VirtualKey.f3, VirtualKey.f4, VirtualKey.f1].sorted())
        XCTAssertTrue(state.activeMediaFKeys.isEmpty)
        XCTAssertTrue(state.activeSpecialFKeys.isEmpty)
        XCTAssertFalse(state.hasHeldFKeys)

        // Releasing physical special keys after drain produces no spurious rewrite
        XCTAssertNil(state.handleSpecialKey(keyCode: VirtualKey.missionControl, isDown: false, enabled: true))
        XCTAssertNil(state.handleSpecialKey(keyCode: VirtualKey.launchpad, isDown: false, enabled: true))
    }
}

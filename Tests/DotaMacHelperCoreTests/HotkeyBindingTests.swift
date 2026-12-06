import XCTest
#if canImport(DotaMacHelper)
@testable import DotaMacHelper
#else
@testable import DotaMacHelperCore
#endif

final class HotkeyBindingTests: XCTestCase {
    func testValidatedAcceptsControlOptionOrCommandCombinations() {
        let ctrlA = HotkeyBinding.validated(keyCode: 0x00, rawModifiers: PublicModifierMask.maskControl)
        XCTAssertNotNil(ctrlA)
        XCTAssertEqual(ctrlA?.keyCode, 0x00)
        XCTAssertEqual(ctrlA?.modifiers, PublicModifierMask.maskControl)

        let optSpace = HotkeyBinding.validated(keyCode: VirtualKey.space, rawModifiers: PublicModifierMask.maskAlternate)
        XCTAssertNotNil(optSpace)
        XCTAssertEqual(optSpace?.modifiers, PublicModifierMask.maskAlternate)

        let cmdShiftP = HotkeyBinding.validated(
            keyCode: 0x23,
            rawModifiers: PublicModifierMask.maskCommand | PublicModifierMask.maskShift
        )
        XCTAssertNotNil(cmdShiftP)
        XCTAssertEqual(cmdShiftP?.modifiers, PublicModifierMask.maskCommand | PublicModifierMask.maskShift)

        // Allow Cmd+Shift+Q and Ctrl+Cmd+Q (only bare Cmd+Q is rejected)
        XCTAssertNotNil(
            HotkeyBinding.validated(
                keyCode: VirtualKey.q,
                rawModifiers: PublicModifierMask.maskCommand | PublicModifierMask.maskShift
            )
        )
        XCTAssertNotNil(
            HotkeyBinding.validated(
                keyCode: VirtualKey.q,
                rawModifiers: PublicModifierMask.maskCommand | PublicModifierMask.maskControl
            )
        )
        XCTAssertNotNil(
            HotkeyBinding.validated(
                keyCode: VirtualKey.q,
                rawModifiers: PublicModifierMask.maskAlternate
            )
        )
    }

    func testValidatedNormalizesUnsupportedModifierBits() {
        let dirtyFlags = PublicModifierMask.maskCommand | PublicModifierMask.maskAlphaShift | DeviceSideMask.leftCommand | 0x01
        let binding = HotkeyBinding.validated(keyCode: 0x00, rawModifiers: dirtyFlags)

        XCTAssertNotNil(binding)
        XCTAssertEqual(binding?.modifiers, PublicModifierMask.maskCommand)
    }

    func testValidatedRejectsBareKeysAndShiftOnly() {
        XCTAssertNil(HotkeyBinding.validated(keyCode: 0x00, rawModifiers: 0))
        XCTAssertNil(HotkeyBinding.validated(keyCode: 0x00, rawModifiers: PublicModifierMask.maskShift))
        XCTAssertNil(HotkeyBinding.validated(keyCode: 0x00, rawModifiers: PublicModifierMask.maskAlphaShift))
        XCTAssertNil(
            HotkeyBinding.validated(
                keyCode: VirtualKey.f1,
                rawModifiers: PublicModifierMask.maskShift | PublicModifierMask.maskAlphaShift
            )
        )
    }

    func testValidatedRejectsModifierOnlyEscapeAndCmdQ() {
        let modifierKeyCodes: [UInt16] = [0x36, 0x37, 0x38, 0x39, 0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x3F]
        for keyCode in modifierKeyCodes {
            XCTAssertNil(
                HotkeyBinding.validated(keyCode: keyCode, rawModifiers: PublicModifierMask.maskCommand),
                "Modifier-only keyCode \(keyCode) should be rejected"
            )
        }

        XCTAssertNil(HotkeyBinding.validated(keyCode: VirtualKey.escape, rawModifiers: PublicModifierMask.maskCommand))
        XCTAssertNil(HotkeyBinding.validated(keyCode: VirtualKey.escape, rawModifiers: PublicModifierMask.maskControl))
        XCTAssertNil(HotkeyBinding.validated(keyCode: VirtualKey.q, rawModifiers: PublicModifierMask.maskCommand))
    }

    func testMatchesNormalizesIncomingFlags() throws {
        let binding = try XCTUnwrap(
            HotkeyBinding.validated(
                keyCode: 0x23,
                rawModifiers: PublicModifierMask.maskControl | PublicModifierMask.maskCommand
            )
        )

        XCTAssertTrue(
            binding.matches(
                keyCode: 0x23,
                rawModifiers: PublicModifierMask.maskControl | PublicModifierMask.maskCommand
            )
        )
        XCTAssertTrue(
            binding.matches(
                keyCode: 0x23,
                rawModifiers: PublicModifierMask.maskControl | PublicModifierMask.maskCommand | PublicModifierMask.maskAlphaShift | DeviceSideMask.leftCommand
            )
        )

        XCTAssertFalse(binding.matches(keyCode: 0x23, rawModifiers: PublicModifierMask.maskControl))
        XCTAssertFalse(
            binding.matches(
                keyCode: 0x23,
                rawModifiers: PublicModifierMask.maskControl | PublicModifierMask.maskCommand | PublicModifierMask.maskShift
            )
        )
        XCTAssertFalse(
            binding.matches(
                keyCode: 0x00,
                rawModifiers: PublicModifierMask.maskControl | PublicModifierMask.maskCommand
            )
        )
    }

    func testDisplayStringModifierOrderAndKeyNames() throws {
        let allMods = try XCTUnwrap(
            HotkeyBinding.validated(
                keyCode: 0x23,
                rawModifiers: PublicModifierMask.maskCommand |
                    PublicModifierMask.maskShift |
                    PublicModifierMask.maskAlternate |
                    PublicModifierMask.maskControl
            )
        )
        XCTAssertEqual(allMods.displayString, "⌃⌥⇧⌘P")

        let expectedKeyNames: [(UInt16, String)] = [
            (0x00, "A"),
            (0x0B, "B"),
            (0x08, "C"),
            (0x02, "D"),
            (0x0E, "E"),
            (0x03, "F"),
            (0x05, "G"),
            (0x04, "H"),
            (0x22, "I"),
            (0x26, "J"),
            (0x28, "K"),
            (0x25, "L"),
            (0x2E, "M"),
            (0x2D, "N"),
            (0x1F, "O"),
            (0x23, "P"),
            (0x0C, "Q"),
            (0x0F, "R"),
            (0x01, "S"),
            (0x11, "T"),
            (0x20, "U"),
            (0x09, "V"),
            (0x0D, "W"),
            (0x07, "X"),
            (0x10, "Y"),
            (0x06, "Z"),
            (0x1D, "0"),
            (0x12, "1"),
            (0x13, "2"),
            (0x14, "3"),
            (0x15, "4"),
            (0x17, "5"),
            (0x16, "6"),
            (0x1A, "7"),
            (0x1C, "8"),
            (0x19, "9"),
            (VirtualKey.f1, "F1"),
            (VirtualKey.f2, "F2"),
            (VirtualKey.f3, "F3"),
            (VirtualKey.f4, "F4"),
            (VirtualKey.f5, "F5"),
            (VirtualKey.f6, "F6"),
            (VirtualKey.f7, "F7"),
            (VirtualKey.f8, "F8"),
            (VirtualKey.f9, "F9"),
            (VirtualKey.f10, "F10"),
            (VirtualKey.f11, "F11"),
            (VirtualKey.f12, "F12"),
            (VirtualKey.space, "Space"),
            (0x24, "Return"),
            (0x30, "Tab"),
            (0x33, "Delete"),
            (0x1B, "-"),
            (0x18, "="),
            (0x21, "["),
            (0x1E, "]"),
            (0x2A, "\\"),
            (0x29, ";"),
            (0x27, "'"),
            (0x2B, ","),
            (0x2F, "."),
            (0x2C, "/"),
            (0x32, "`"),
            (200, "Key(200)"),
        ]

        for (code, expectedName) in expectedKeyNames {
            let binding = try XCTUnwrap(HotkeyBinding.validated(keyCode: code, rawModifiers: PublicModifierMask.maskControl))
            XCTAssertEqual(binding.displayString, "⌃\(expectedName)")
        }
    }

    func testCodableRoundTripAndInvalidPayloadRejection() throws {
        let original = try XCTUnwrap(
            HotkeyBinding.validated(
                keyCode: VirtualKey.f8,
                rawModifiers: PublicModifierMask.maskAlternate | PublicModifierMask.maskCommand
            )
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(HotkeyBinding.self, from: data)
        XCTAssertEqual(decoded, original)

        // Extra unsupported bits are stripped during decoding
        let noisyModifiers = PublicModifierMask.maskControl | PublicModifierMask.maskAlphaShift | DeviceSideMask.leftCommand
        let noisyJSON = Data(#"{"keyCode":0,"modifiers":\#(noisyModifiers)}"#.utf8)
        let noisyDecoded = try JSONDecoder().decode(HotkeyBinding.self, from: noisyJSON)
        XCTAssertEqual(noisyDecoded.modifiers, PublicModifierMask.maskControl)

        let invalidPayloads = [
            #"{"keyCode":0,"modifiers":0}"#,
            #"{"keyCode":0,"modifiers":\#(PublicModifierMask.maskShift)}"#,
            #"{"keyCode":\#(VirtualKey.escape),"modifiers":\#(PublicModifierMask.maskCommand)}"#,
            #"{"keyCode":\#(VirtualKey.leftCommand),"modifiers":\#(PublicModifierMask.maskCommand)}"#,
            #"{"keyCode":\#(VirtualKey.q),"modifiers":\#(PublicModifierMask.maskCommand)}"#,
        ]

        for payload in invalidPayloads {
            XCTAssertThrowsError(
                try JSONDecoder().decode(HotkeyBinding.self, from: Data(payload.utf8)),
                "Expected invalid payload to throw: \(payload)"
            )
        }
    }
}

import XCTest
#if canImport(DotaMacHelper)
@testable import DotaMacHelper
#else
@testable import DotaMacHelperCore
#endif

final class SettingsSnapshotTests: XCTestCase {
    func testDefaultValues() {
        let defaults = SettingsSnapshot.defaultValues
        XCTAssertFalse(defaults.masterEnabled)
        XCTAssertTrue(defaults.blockCmdQ)
        XCTAssertFalse(defaults.blockCmdHM)
        XCTAssertFalse(defaults.blockCmdSpace)
        XCTAssertTrue(defaults.swapLeftCmdOpt)
        XCTAssertTrue(defaults.swapRightCmdOpt)
        XCTAssertTrue(defaults.fkeysAsStandard)
        XCTAssertEqual(defaults.scope, .dotaOnly)
        XCTAssertEqual(defaults.customTargetApps, [])
        XCTAssertNil(defaults.toggleHotkey)
    }

    func testFullRoundTripEncodeDecode() throws {
        let customApp = try XCTUnwrap(TargetAppRule.normalized(bundleIdentifier: "com.example.game", displayName: "Example Game"))
        let hotkey = try XCTUnwrap(
            HotkeyBinding.validated(
                keyCode: 0x23,
                rawModifiers: PublicModifierMask.maskControl | PublicModifierMask.maskAlternate
            )
        )
        let original = SettingsSnapshot(
            masterEnabled: true,
            blockCmdQ: false,
            blockCmdHM: true,
            blockCmdSpace: true,
            swapLeftCmdOpt: false,
            swapRightCmdOpt: true,
            fkeysAsStandard: false,
            scope: .global,
            customTargetApps: [customApp],
            toggleHotkey: hotkey
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(SettingsSnapshot.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func testPartialJSONFallsBackToDefaultsForMissingFields() throws {
        let partialJSON = #"{"masterEnabled":true,"blockCmdQ":false}"#
        let data = Data(partialJSON.utf8)
        let decoded = try JSONDecoder().decode(SettingsSnapshot.self, from: data)

        XCTAssertTrue(decoded.masterEnabled)
        XCTAssertFalse(decoded.blockCmdQ)
        XCTAssertFalse(decoded.blockCmdHM)
        XCTAssertFalse(decoded.blockCmdSpace)
        XCTAssertEqual(decoded.swapLeftCmdOpt, SettingsSnapshot.defaultValues.swapLeftCmdOpt)
        XCTAssertEqual(decoded.swapRightCmdOpt, SettingsSnapshot.defaultValues.swapRightCmdOpt)
        XCTAssertEqual(decoded.fkeysAsStandard, SettingsSnapshot.defaultValues.fkeysAsStandard)
        XCTAssertEqual(decoded.scope, SettingsSnapshot.defaultValues.scope)
        XCTAssertEqual(decoded.customTargetApps, [])
        XCTAssertNil(decoded.toggleHotkey)

        let emptyDecoded = try JSONDecoder().decode(SettingsSnapshot.self, from: Data("{}".utf8))
        XCTAssertEqual(emptyDecoded, SettingsSnapshot.defaultValues)
    }

    func testLegacyV10ToV13JSONDecodesWithDefaultCustomAppsAndToggleHotkey() throws {
        let legacyV10ToV12JSON = """
        {
          "masterEnabled": true,
          "blockCmdQ": true,
          "swapLeftCmdOpt": false,
          "swapRightCmdOpt": true,
          "fkeysAsStandard": false,
          "scope": "global"
        }
        """
        let decodedV12 = try JSONDecoder().decode(SettingsSnapshot.self, from: Data(legacyV10ToV12JSON.utf8))

        XCTAssertTrue(decodedV12.masterEnabled)
        XCTAssertTrue(decodedV12.blockCmdQ)
        XCTAssertFalse(decodedV12.blockCmdHM)
        XCTAssertFalse(decodedV12.blockCmdSpace)
        XCTAssertFalse(decodedV12.swapLeftCmdOpt)
        XCTAssertTrue(decodedV12.swapRightCmdOpt)
        XCTAssertFalse(decodedV12.fkeysAsStandard)
        XCTAssertEqual(decodedV12.scope, .global)
        XCTAssertEqual(decodedV12.customTargetApps, [])
        XCTAssertNil(decodedV12.toggleHotkey)

        let legacyV13JSON = """
        {
          "masterEnabled": true,
          "blockCmdQ": true,
          "blockCmdHM": true,
          "blockCmdSpace": true,
          "swapLeftCmdOpt": true,
          "swapRightCmdOpt": false,
          "fkeysAsStandard": true,
          "scope": "dotaOnly"
        }
        """
        let decodedV13 = try JSONDecoder().decode(SettingsSnapshot.self, from: Data(legacyV13JSON.utf8))
        XCTAssertTrue(decodedV13.blockCmdHM)
        XCTAssertTrue(decodedV13.blockCmdSpace)
        XCTAssertEqual(decodedV13.scope, .dotaOnly)
        XCTAssertEqual(decodedV13.customTargetApps, [])
        XCTAssertNil(decodedV13.toggleHotkey)
    }

    func testCustomTargetAppsDecodesSafelyAndDeduplicatesPreservingOrder() throws {
        let json = """
        {
          "masterEnabled": true,
          "customTargetApps": [
            {"bundleIdentifier": "com.first.app", "displayName": "First"},
            {"bundleIdentifier": "   ", "displayName": "Invalid Empty"},
            "not-an-object",
            {"bundleIdentifier": "COM.FIRST.APP", "displayName": "Duplicate Uppercase"},
            {"bundleIdentifier": "com.second.app", "displayName": "Second"}
          ]
        }
        """
        let decoded = try JSONDecoder().decode(SettingsSnapshot.self, from: Data(json.utf8))

        XCTAssertTrue(decoded.masterEnabled)
        XCTAssertEqual(decoded.customTargetApps.count, 2)
        XCTAssertEqual(decoded.customTargetApps[0].bundleIdentifier, "com.first.app")
        XCTAssertEqual(decoded.customTargetApps[0].displayName, "First")
        XCTAssertEqual(decoded.customTargetApps[1].bundleIdentifier, "com.second.app")
        XCTAssertEqual(decoded.customTargetApps[1].displayName, "Second")
    }

    func testInvalidToggleHotkeyAndNonArrayCustomAppsFallBackSafely() throws {
        let json = """
        {
          "masterEnabled": true,
          "customTargetApps": "invalid-not-array",
          "toggleHotkey": {"keyCode": 0, "modifiers": 0}
        }
        """
        let decoded = try JSONDecoder().decode(SettingsSnapshot.self, from: Data(json.utf8))

        XCTAssertTrue(decoded.masterEnabled)
        XCTAssertEqual(decoded.customTargetApps, [])
        XCTAssertNil(decoded.toggleHotkey)
    }

    func testInvalidScopeFallsBackToDefaultScopeWithoutWipingOtherFields() throws {
        let json = #"{"masterEnabled":true,"swapLeftCmdOpt":false,"scope":"unknownFutureMode"}"#
        let decoded = try JSONDecoder().decode(SettingsSnapshot.self, from: Data(json.utf8))

        XCTAssertTrue(decoded.masterEnabled)
        XCTAssertFalse(decoded.swapLeftCmdOpt)
        XCTAssertFalse(decoded.blockCmdHM)
        XCTAssertFalse(decoded.blockCmdSpace)
        XCTAssertEqual(decoded.scope, .dotaOnly)
    }

    func testScopeModeCasesAndLabels() {
        XCTAssertEqual(ScopeMode.allCases, [.global, .dotaOnly])
        XCTAssertFalse(ScopeMode.global.label.isEmpty)
        XCTAssertFalse(ScopeMode.dotaOnly.label.isEmpty)
        XCTAssertNotEqual(ScopeMode.global.label, ScopeMode.dotaOnly.label)
    }

    func testInterceptorConfigEqualityAndDefaults() {
        let a = InterceptorConfig(
            shouldIntercept: true,
            blockCmdQ: true,
            swapLeftCmdOpt: false,
            swapRightCmdOpt: true,
            fkeysAsStandard: true
        )
        let b = InterceptorConfig(
            shouldIntercept: true,
            blockCmdQ: true,
            blockCmdHM: false,
            blockCmdSpace: false,
            swapLeftCmdOpt: false,
            swapRightCmdOpt: true,
            fkeysAsStandard: true
        )
        let c = InterceptorConfig(
            shouldIntercept: false,
            blockCmdQ: true,
            swapLeftCmdOpt: false,
            swapRightCmdOpt: true,
            fkeysAsStandard: true
        )
        let d = InterceptorConfig(
            shouldIntercept: true,
            blockCmdQ: true,
            blockCmdHM: true,
            blockCmdSpace: false,
            swapLeftCmdOpt: false,
            swapRightCmdOpt: true,
            fkeysAsStandard: true
        )
        let e = InterceptorConfig(
            shouldIntercept: true,
            blockCmdQ: true,
            blockCmdHM: false,
            blockCmdSpace: true,
            swapLeftCmdOpt: false,
            swapRightCmdOpt: true,
            fkeysAsStandard: true
        )
        XCTAssertFalse(a.blockCmdHM)
        XCTAssertFalse(a.blockCmdSpace)
        XCTAssertNil(a.toggleHotkey)
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
        XCTAssertNotEqual(a, d)
        XCTAssertNotEqual(a, e)
    }

    func testInterceptorConfigNeedsTapActiveWithShouldInterceptAndToggleHotkey() throws {
        let hotkey = try XCTUnwrap(
            HotkeyBinding.validated(keyCode: 0x23, rawModifiers: PublicModifierMask.maskControl)
        )
        var config = InterceptorConfig(
            shouldIntercept: false,
            blockCmdQ: true,
            swapLeftCmdOpt: true,
            swapRightCmdOpt: true,
            fkeysAsStandard: true
        )
        XCTAssertFalse(config.needsTapActive)

        config.toggleHotkey = hotkey
        XCTAssertTrue(config.needsTapActive)

        config.toggleHotkey = nil
        XCTAssertFalse(config.needsTapActive)

        config.shouldIntercept = true
        XCTAssertTrue(config.needsTapActive)

        let interceptOnly = InterceptorConfig(
            shouldIntercept: true,
            blockCmdQ: false,
            swapLeftCmdOpt: false,
            swapRightCmdOpt: false,
            fkeysAsStandard: false
        )
        XCTAssertTrue(interceptOnly.needsTapActive)

        config.shouldIntercept = false
        XCTAssertFalse(config.needsTapActive)
    }
}

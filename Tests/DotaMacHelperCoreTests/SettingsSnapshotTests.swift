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
    }

    func testFullRoundTripEncodeDecode() throws {
        let original = SettingsSnapshot(
            masterEnabled: true,
            blockCmdQ: false,
            blockCmdHM: true,
            blockCmdSpace: true,
            swapLeftCmdOpt: false,
            swapRightCmdOpt: true,
            fkeysAsStandard: false,
            scope: .global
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

        let emptyDecoded = try JSONDecoder().decode(SettingsSnapshot.self, from: Data("{}".utf8))
        XCTAssertEqual(emptyDecoded, SettingsSnapshot.defaultValues)
    }

    func testLegacyV10ToV12JSONDecodesNewShortcutFlagsAsFalse() throws {
        let legacyJSON = """
        {
          "masterEnabled": true,
          "blockCmdQ": true,
          "swapLeftCmdOpt": false,
          "swapRightCmdOpt": true,
          "fkeysAsStandard": false,
          "scope": "global"
        }
        """
        let decoded = try JSONDecoder().decode(SettingsSnapshot.self, from: Data(legacyJSON.utf8))

        XCTAssertTrue(decoded.masterEnabled)
        XCTAssertTrue(decoded.blockCmdQ)
        XCTAssertFalse(decoded.blockCmdHM)
        XCTAssertFalse(decoded.blockCmdSpace)
        XCTAssertFalse(decoded.swapLeftCmdOpt)
        XCTAssertTrue(decoded.swapRightCmdOpt)
        XCTAssertFalse(decoded.fkeysAsStandard)
        XCTAssertEqual(decoded.scope, .global)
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
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
        XCTAssertNotEqual(a, d)
        XCTAssertNotEqual(a, e)
    }

    func testInterceptorConfigNeedsTapActiveMatchesShouldIntercept() {
        var config = InterceptorConfig(
            shouldIntercept: false,
            blockCmdQ: true,
            swapLeftCmdOpt: true,
            swapRightCmdOpt: true,
            fkeysAsStandard: true
        )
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

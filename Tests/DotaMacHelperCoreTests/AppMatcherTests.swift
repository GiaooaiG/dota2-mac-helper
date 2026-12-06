import XCTest
#if canImport(DotaMacHelper)
@testable import DotaMacHelper
#else
@testable import DotaMacHelperCore
#endif

final class AppMatcherTests: XCTestCase {
    func testMatchesExactBundleIdentifier() {
        XCTAssertTrue(
            AppMatcher.isTargetApp(
                bundleIdentifier: "com.valvesoftware.dota2",
                localizedName: nil,
                executableName: nil
            )
        )
    }

    func testMatchesCaseInsensitiveBundleIdentifier() {
        XCTAssertTrue(
            AppMatcher.isTargetApp(
                bundleIdentifier: "COM.ValveSoftware.Dota2",
                localizedName: "Some App",
                executableName: "bin"
            )
        )
    }

    func testMatchesLocalizedNameKeywordFallback() {
        XCTAssertTrue(
            AppMatcher.isTargetApp(
                bundleIdentifier: nil,
                localizedName: "Dota2",
                executableName: nil
            )
        )
        XCTAssertTrue(
            AppMatcher.isTargetApp(
                bundleIdentifier: "com.other.launcher",
                localizedName: "Launch dota2 client",
                executableName: nil
            )
        )
    }

    func testMatchesExecutableNameKeywordFallback() {
        XCTAssertTrue(
            AppMatcher.isTargetApp(
                bundleIdentifier: nil,
                localizedName: nil,
                executableName: "dota2"
            )
        )
        XCTAssertTrue(
            AppMatcher.isTargetApp(
                bundleIdentifier: nil,
                localizedName: nil,
                executableName: "Dota2_osx64"
            )
        )
    }

    func testNonTargetAppsReturnFalse() {
        XCTAssertFalse(
            AppMatcher.isTargetApp(
                bundleIdentifier: "com.apple.finder",
                localizedName: "Finder",
                executableName: "Finder"
            )
        )
        XCTAssertFalse(
            AppMatcher.isTargetApp(
                bundleIdentifier: "com.valvesoftware.steam",
                localizedName: "Steam",
                executableName: "steam_osx"
            )
        )
        XCTAssertFalse(
            AppMatcher.isTargetApp(
                bundleIdentifier: nil,
                localizedName: nil,
                executableName: nil
            )
        )
    }

    func testTargetAppRuleNormalized() {
        let withDefaultName = TargetAppRule.normalized(bundleIdentifier: "  COM.Example.Game  ")
        XCTAssertEqual(withDefaultName?.bundleIdentifier, "com.example.game")
        XCTAssertEqual(withDefaultName?.displayName, "COM.Example.Game")
        XCTAssertEqual(withDefaultName?.id, "com.example.game")

        let withBlankName = TargetAppRule.normalized(bundleIdentifier: "com.example.game", displayName: "   \n ")
        XCTAssertEqual(withBlankName?.bundleIdentifier, "com.example.game")
        XCTAssertEqual(withBlankName?.displayName, "com.example.game")

        let withCustomName = TargetAppRule.normalized(bundleIdentifier: "COM.Example.Game", displayName: "  Example Game  ")
        XCTAssertEqual(withCustomName?.bundleIdentifier, "com.example.game")
        XCTAssertEqual(withCustomName?.displayName, "Example Game")

        XCTAssertNil(TargetAppRule.normalized(bundleIdentifier: ""))
        XCTAssertNil(TargetAppRule.normalized(bundleIdentifier: "   \t\n "))
        XCTAssertNil(TargetAppRule.normalized(bundleIdentifier: "com.example game"))
    }

    func testTargetAppRuleCodableNormalizesAndRejectsEmptyBundleId() throws {
        let json = Data(#"{"bundleIdentifier":"  COM.Foo.Bar  ","displayName":"  Foo Bar  "}"#.utf8)
        let decoded = try JSONDecoder().decode(TargetAppRule.self, from: json)
        XCTAssertEqual(decoded.bundleIdentifier, "com.foo.bar")
        XCTAssertEqual(decoded.displayName, "Foo Bar")

        let emptyJSON = Data(#"{"bundleIdentifier":"   ","displayName":"Empty"}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(TargetAppRule.self, from: emptyJSON))
    }

    func testMatchedAppNameBuiltInPriorityAndCustomRules() throws {
        let customDota = try XCTUnwrap(TargetAppRule.normalized(bundleIdentifier: "com.valvesoftware.dota2", displayName: "Custom Dota"))
        let customGame = try XCTUnwrap(TargetAppRule.normalized(bundleIdentifier: "com.blizzard.sc2", displayName: "StarCraft II"))
        let emptyDisplayRule = TargetAppRule(bundleIdentifier: "com.example.blankname", displayName: "")

        let rules = [customDota, customGame, emptyDisplayRule]

        // Built-in Dota 2 wins over custom rules and localizedName
        XCTAssertEqual(
            AppMatcher.matchedAppName(
                bundleIdentifier: "COM.ValveSoftware.Dota2",
                localizedName: "My Dota",
                executableName: nil,
                customRules: rules
            ),
            "Dota 2"
        )
        XCTAssertEqual(
            AppMatcher.matchedAppName(
                bundleIdentifier: "com.blizzard.sc2",
                localizedName: "dota2 wrapper",
                executableName: nil,
                customRules: rules
            ),
            "Dota 2"
        )

        // Custom rule matches case-insensitively with whitespace trimmed
        XCTAssertEqual(
            AppMatcher.matchedAppName(
                bundleIdentifier: "  COM.Blizzard.SC2 ",
                localizedName: "SC2",
                executableName: nil,
                customRules: rules
            ),
            "StarCraft II"
        )
        XCTAssertTrue(
            AppMatcher.isTargetApp(
                bundleIdentifier: "com.blizzard.sc2",
                localizedName: "SC2",
                executableName: nil,
                customRules: rules
            )
        )

        // Empty displayName falls back to localizedName, then bundleIdentifier
        XCTAssertEqual(
            AppMatcher.matchedAppName(
                bundleIdentifier: "com.example.blankname",
                localizedName: "Blank App",
                executableName: nil,
                customRules: rules
            ),
            "Blank App"
        )
        XCTAssertEqual(
            AppMatcher.matchedAppName(
                bundleIdentifier: "com.example.blankname",
                localizedName: nil,
                executableName: nil,
                customRules: rules
            ),
            "com.example.blankname"
        )

        // Unmatched returns nil
        XCTAssertNil(
            AppMatcher.matchedAppName(
                bundleIdentifier: "com.apple.safari",
                localizedName: "Safari",
                executableName: "Safari",
                customRules: rules
            )
        )
    }
}

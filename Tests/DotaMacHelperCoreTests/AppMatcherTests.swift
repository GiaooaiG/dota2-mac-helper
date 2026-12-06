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
}

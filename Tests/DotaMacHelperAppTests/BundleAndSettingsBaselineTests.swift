import AppKit
import Foundation
import XCTest
@testable import DotaMacHelper

@MainActor
private final class CallbackCounter {
    var count = 0
}

@MainActor
final class BundleAndSettingsBaselineTests: XCTestCase {
    private func makeIsolatedDefaults() throws -> (defaults: UserDefaults, suiteName: String) {
        let suiteName = "com.dotamac.helper.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return (defaults, suiteName)
    }

    func testHostBundleMetadataAndUIElementConfiguration() throws {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.dotamac.helper")

        let info = try XCTUnwrap(Bundle.main.infoDictionary)
        XCTAssertEqual(info["CFBundleName"] as? String, "DotaMacHelper")
        XCTAssertEqual(info["CFBundleDisplayName"] as? String, "Dota Mac 助手")
        XCTAssertEqual(info["CFBundleShortVersionString"] as? String, "1.4.0")
        XCTAssertEqual(info["CFBundleVersion"] as? String, "5")
        XCTAssertEqual(info["LSMinimumSystemVersion"] as? String, "14.0")

        let lsuiElement = info["LSUIElement"]
        let isAgentApp = (lsuiElement as? Bool) == true
            || (lsuiElement as? NSNumber)?.boolValue == true
            || (lsuiElement as? String)?.uppercased() == "YES"
            || (lsuiElement as? String) == "1"
        XCTAssertTrue(isAgentApp, "Expected LSUIElement to be truthy in host app Info.plist")
    }

    func testCompiledAppIconAssetPresentInHostBundle() throws {
        let resourceURL = try XCTUnwrap(Bundle.main.resourceURL)
        let icnsURL = resourceURL.appendingPathComponent("AppIcon.icns")
        let carURL = resourceURL.appendingPathComponent("Assets.car")

        let icnsSize = (try? FileManager.default.attributesOfItem(atPath: icnsURL.path)[.size] as? NSNumber)?.intValue ?? 0
        let carSize = (try? FileManager.default.attributesOfItem(atPath: carURL.path)[.size] as? NSNumber)?.intValue ?? 0

        XCTAssertGreaterThan(
            icnsSize,
            0,
            "Expected non-empty compiled AppIcon.icns inside \(resourceURL.path)"
        )
        XCTAssertTrue(
            icnsSize > 0 || carSize > 0,
            "Expected compiled AppIcon.icns or Assets.car inside \(resourceURL.path)"
        )

        let info = try XCTUnwrap(Bundle.main.infoDictionary)
        let iconFile = info["CFBundleIconFile"] as? String
        let iconName = info["CFBundleIconName"] as? String
        XCTAssertTrue(
            iconFile == "AppIcon" || iconFile == "AppIcon.icns" || iconName == "AppIcon",
            "Expected CFBundleIconFile or CFBundleIconName to reference AppIcon, got CFBundleIconFile=\(String(describing: iconFile)), CFBundleIconName=\(String(describing: iconName))"
        )
    }

    func testXCTestHostGuardPreventsCoordinatorStartAndTapCreation() {
        XCTAssertNotNil(
            ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"],
            "Expected XCTestConfigurationFilePath to be set under TEST_HOST execution"
        )

        let delegate = AppDelegate()
        XCTAssertFalse(delegate.coordinator.state.isInterceptorActive)
        XCTAssertFalse(delegate.coordinator.state.hasAccessibilityPermission)
        XCTAssertFalse(delegate.coordinator.state.isDota2Frontmost)
        XCTAssertFalse(delegate.coordinator.state.needsInputMonitoringHint)
        XCTAssertNil(delegate.coordinator.state.onConfigChanged)
        XCTAssertNil(delegate.coordinator.state.onTargetAppsChanged)
        XCTAssertNil(delegate.coordinator.state.onRefreshRequested)
        XCTAssertNil(delegate.coordinator.state.onToggleLaunchAtLogin)

        delegate.applicationDidFinishLaunching(
            Notification(name: NSApplication.didFinishLaunchingNotification)
        )
        XCTAssertFalse(delegate.coordinator.state.isInterceptorActive)
        XCTAssertFalse(delegate.coordinator.state.hasAccessibilityPermission)
        XCTAssertFalse(delegate.coordinator.state.needsInputMonitoringHint)
        XCTAssertNil(delegate.coordinator.state.onConfigChanged)
        XCTAssertNil(delegate.coordinator.state.onTargetAppsChanged)
        XCTAssertNil(delegate.coordinator.state.onRefreshRequested)
        XCTAssertNil(delegate.coordinator.state.onToggleLaunchAtLogin)

        delegate.applicationWillTerminate(
            Notification(name: NSApplication.willTerminateNotification)
        )
        XCTAssertFalse(delegate.coordinator.state.isInterceptorActive)
    }

    func testAppStateIsolatedUserDefaultsPersistenceAndCorruptFallback() throws {
        let settingsKey = "com.dotamac.helper.settings.v1"
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertNil(defaults.data(forKey: settingsKey))

        let state = AppState(defaults: defaults)
        XCTAssertEqual(state.masterEnabled, SettingsSnapshot.defaultValues.masterEnabled)
        XCTAssertEqual(state.blockCmdQ, SettingsSnapshot.defaultValues.blockCmdQ)
        XCTAssertEqual(state.blockCmdHM, SettingsSnapshot.defaultValues.blockCmdHM)
        XCTAssertEqual(state.blockCmdSpace, SettingsSnapshot.defaultValues.blockCmdSpace)
        XCTAssertEqual(state.swapLeftCmdOpt, SettingsSnapshot.defaultValues.swapLeftCmdOpt)
        XCTAssertEqual(state.swapRightCmdOpt, SettingsSnapshot.defaultValues.swapRightCmdOpt)
        XCTAssertEqual(state.fkeysAsStandard, SettingsSnapshot.defaultValues.fkeysAsStandard)
        XCTAssertEqual(state.scope, SettingsSnapshot.defaultValues.scope)
        XCTAssertEqual(state.customTargetApps, [])
        XCTAssertNil(state.toggleHotkey)

        let hotkey = try XCTUnwrap(
            HotkeyBinding.validated(
                keyCode: 0x23,
                rawModifiers: PublicModifierMask.maskControl | PublicModifierMask.maskAlternate
            )
        )
        state.masterEnabled = true
        state.blockCmdQ = false
        state.blockCmdHM = true
        state.blockCmdSpace = true
        state.swapLeftCmdOpt = false
        state.swapRightCmdOpt = false
        state.fkeysAsStandard = false
        state.scope = .global
        state.toggleHotkey = hotkey
        XCTAssertTrue(state.addCustomTargetApp(bundleIdentifier: " com.Example.Custom ", displayName: "Custom App"))

        let persistedData = try XCTUnwrap(defaults.data(forKey: settingsKey))
        let persistedSnapshot = try JSONDecoder().decode(SettingsSnapshot.self, from: persistedData)
        XCTAssertEqual(
            persistedSnapshot,
            SettingsSnapshot(
                masterEnabled: true,
                blockCmdQ: false,
                blockCmdHM: true,
                blockCmdSpace: true,
                swapLeftCmdOpt: false,
                swapRightCmdOpt: false,
                fkeysAsStandard: false,
                scope: .global,
                customTargetApps: [TargetAppRule(bundleIdentifier: "com.example.custom", displayName: "Custom App")],
                toggleHotkey: hotkey
            )
        )

        let reloaded = AppState(defaults: defaults)
        XCTAssertTrue(reloaded.masterEnabled)
        XCTAssertFalse(reloaded.blockCmdQ)
        XCTAssertTrue(reloaded.blockCmdHM)
        XCTAssertTrue(reloaded.blockCmdSpace)
        XCTAssertFalse(reloaded.swapLeftCmdOpt)
        XCTAssertFalse(reloaded.swapRightCmdOpt)
        XCTAssertFalse(reloaded.fkeysAsStandard)
        XCTAssertEqual(reloaded.scope, .global)
        XCTAssertEqual(reloaded.toggleHotkey, hotkey)
        XCTAssertEqual(
            reloaded.customTargetApps,
            [TargetAppRule(bundleIdentifier: "com.example.custom", displayName: "Custom App")]
        )

        defaults.set(Data("corrupt-json".utf8), forKey: settingsKey)
        let fallbackState = AppState(defaults: defaults)
        XCTAssertEqual(fallbackState.masterEnabled, SettingsSnapshot.defaultValues.masterEnabled)
        XCTAssertEqual(fallbackState.blockCmdQ, SettingsSnapshot.defaultValues.blockCmdQ)
        XCTAssertEqual(fallbackState.blockCmdHM, SettingsSnapshot.defaultValues.blockCmdHM)
        XCTAssertEqual(fallbackState.blockCmdSpace, SettingsSnapshot.defaultValues.blockCmdSpace)
        XCTAssertEqual(fallbackState.swapLeftCmdOpt, SettingsSnapshot.defaultValues.swapLeftCmdOpt)
        XCTAssertEqual(fallbackState.swapRightCmdOpt, SettingsSnapshot.defaultValues.swapRightCmdOpt)
        XCTAssertEqual(fallbackState.fkeysAsStandard, SettingsSnapshot.defaultValues.fkeysAsStandard)
        XCTAssertEqual(fallbackState.scope, SettingsSnapshot.defaultValues.scope)
        XCTAssertEqual(fallbackState.customTargetApps, [])
        XCTAssertNil(fallbackState.toggleHotkey)
    }

    func testAppStateCustomTargetAppValidationAndCallbacks() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults)
        let configCounter = CallbackCounter()
        let targetAppsCounter = CallbackCounter()
        state.onConfigChanged = { configCounter.count += 1 }
        state.onTargetAppsChanged = { targetAppsCounter.count += 1 }

        XCTAssertFalse(state.addCustomTargetApp(bundleIdentifier: "   "))
        XCTAssertFalse(state.addCustomTargetApp(bundleIdentifier: "com.valvesoftware.dota2"))
        XCTAssertFalse(state.addCustomTargetApp(bundleIdentifier: "COM.VALVESOFTWARE.DOTA2"))
        XCTAssertEqual(configCounter.count, 0)
        XCTAssertEqual(targetAppsCounter.count, 0)

        XCTAssertTrue(state.addCustomTargetApp(bundleIdentifier: "com.example.Overlay", displayName: "Overlay"))
        XCTAssertFalse(state.addCustomTargetApp(bundleIdentifier: "COM.EXAMPLE.OVERLAY", displayName: "Dup"))
        XCTAssertEqual(state.customTargetApps.count, 1)
        XCTAssertEqual(state.customTargetApps[0].bundleIdentifier, "com.example.overlay")
        XCTAssertEqual(configCounter.count, 1)
        XCTAssertEqual(targetAppsCounter.count, 1)

        state.removeCustomTargetApp(bundleIdentifier: "com.nonexistent.app")
        XCTAssertEqual(configCounter.count, 1)
        XCTAssertEqual(targetAppsCounter.count, 1)

        state.removeCustomTargetApp(bundleIdentifier: "COM.EXAMPLE.OVERLAY")
        XCTAssertTrue(state.customTargetApps.isEmpty)
        XCTAssertEqual(configCounter.count, 2)
        XCTAssertEqual(targetAppsCounter.count, 2)
    }

    func testAppStateResetToDefaultsBatchesNotificationsAndPreservesRuntimeFlags() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults)
        let hotkey = try XCTUnwrap(
            HotkeyBinding.validated(keyCode: 0x00, rawModifiers: PublicModifierMask.maskControl)
        )
        state.masterEnabled = true
        state.blockCmdQ = false
        state.blockCmdHM = true
        state.blockCmdSpace = true
        state.swapLeftCmdOpt = false
        state.swapRightCmdOpt = false
        state.fkeysAsStandard = false
        state.scope = .global
        state.toggleHotkey = hotkey
        XCTAssertTrue(state.addCustomTargetApp(bundleIdentifier: "com.example.game", displayName: "Game"))

        state.hasAccessibilityPermission = true
        state.isDota2Frontmost = true
        state.isInterceptorActive = true

        let configCounter = CallbackCounter()
        let targetAppsCounter = CallbackCounter()
        state.onConfigChanged = { configCounter.count += 1 }
        state.onTargetAppsChanged = { targetAppsCounter.count += 1 }

        state.resetToDefaults()

        XCTAssertEqual(configCounter.count, 1)
        XCTAssertEqual(targetAppsCounter.count, 1)
        XCTAssertEqual(state.masterEnabled, SettingsSnapshot.defaultValues.masterEnabled)
        XCTAssertEqual(state.blockCmdQ, SettingsSnapshot.defaultValues.blockCmdQ)
        XCTAssertEqual(state.blockCmdHM, SettingsSnapshot.defaultValues.blockCmdHM)
        XCTAssertEqual(state.blockCmdSpace, SettingsSnapshot.defaultValues.blockCmdSpace)
        XCTAssertEqual(state.swapLeftCmdOpt, SettingsSnapshot.defaultValues.swapLeftCmdOpt)
        XCTAssertEqual(state.swapRightCmdOpt, SettingsSnapshot.defaultValues.swapRightCmdOpt)
        XCTAssertEqual(state.fkeysAsStandard, SettingsSnapshot.defaultValues.fkeysAsStandard)
        XCTAssertEqual(state.scope, SettingsSnapshot.defaultValues.scope)
        XCTAssertEqual(state.customTargetApps, [])
        XCTAssertNil(state.toggleHotkey)

        XCTAssertTrue(state.hasAccessibilityPermission)
        XCTAssertTrue(state.isDota2Frontmost)
        XCTAssertTrue(state.isInterceptorActive)

        let reloaded = AppState(defaults: defaults)
        XCTAssertEqual(reloaded.masterEnabled, SettingsSnapshot.defaultValues.masterEnabled)
        XCTAssertEqual(reloaded.blockCmdQ, SettingsSnapshot.defaultValues.blockCmdQ)
        XCTAssertEqual(reloaded.scope, SettingsSnapshot.defaultValues.scope)
        XCTAssertEqual(reloaded.customTargetApps, [])
        XCTAssertNil(reloaded.toggleHotkey)
    }

    func testAppStateShouldInterceptIsTapSuspendedAndStatusBarInvariants() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults)
        let hotkey = try XCTUnwrap(
            HotkeyBinding.validated(keyCode: 0x23, rawModifiers: PublicModifierMask.maskControl)
        )
        state.toggleHotkey = hotkey

        // Missing accessibility permission
        state.masterEnabled = true
        state.hasAccessibilityPermission = false
        state.isInterceptorActive = false
        XCTAssertFalse(state.shouldIntercept)
        XCTAssertFalse(state.isTapSuspended)
        XCTAssertEqual(state.statusBarSymbol, "exclamationmark.shield")
        XCTAssertFalse(state.statusBarTooltip.isEmpty)

        // Accessibility granted, Input Monitoring hint active
        state.hasAccessibilityPermission = true
        state.needsInputMonitoringHint = true
        XCTAssertEqual(state.statusBarSymbol, "exclamationmark.shield")

        // Ready, master disabled while tap active -> suspended standby
        state.needsInputMonitoringHint = false
        state.masterEnabled = false
        state.isInterceptorActive = true
        XCTAssertFalse(state.shouldIntercept)
        XCTAssertTrue(state.isTapSuspended)
        XCTAssertEqual(state.statusBarSymbol, "gamecontroller")

        // Master enabled, tap inactive -> warning triangle
        state.masterEnabled = true
        state.isInterceptorActive = false
        XCTAssertFalse(state.isTapSuspended)
        XCTAssertEqual(state.statusBarSymbol, "exclamationmark.triangle")

        // Dota-only standby vs active
        state.isInterceptorActive = true
        state.scope = .dotaOnly
        state.isDota2Frontmost = false
        XCTAssertFalse(state.shouldIntercept)
        XCTAssertTrue(state.isTapSuspended)
        XCTAssertEqual(state.statusBarSymbol, "gamecontroller")
        XCTAssertFalse(state.interceptorConfig.shouldIntercept)
        XCTAssertEqual(state.interceptorConfig.toggleHotkey, hotkey)

        state.isDota2Frontmost = true
        XCTAssertTrue(state.shouldIntercept)
        XCTAssertFalse(state.isTapSuspended)
        XCTAssertEqual(state.statusBarSymbol, "gamecontroller.fill")
        XCTAssertTrue(state.interceptorConfig.shouldIntercept)

        // Global scope intercepts even when Dota 2 is not frontmost
        state.scope = .global
        state.isDota2Frontmost = false
        XCTAssertTrue(state.shouldIntercept)
        XCTAssertFalse(state.isTapSuspended)
        XCTAssertEqual(state.statusBarSymbol, "gamecontroller.fill")

        // Hotkey recording suppresses interception and toggleHotkey in snapshot
        state.isRecordingHotkey = true
        XCTAssertFalse(state.shouldIntercept)
        XCTAssertTrue(state.isTapSuspended)
        XCTAssertFalse(state.interceptorConfig.shouldIntercept)
        XCTAssertNil(state.interceptorConfig.toggleHotkey)
    }

    func testLaunchAtLoginStatusLabelsAreUniqueAndNonEmpty() {
        let statuses: [LaunchAtLoginStatus] = [.enabled, .requiresApproval, .disabled, .unavailable]
        let labels = statuses.map(\.label)
        XCTAssertTrue(labels.allSatisfy { !$0.isEmpty })
        XCTAssertEqual(Set(labels).count, statuses.count)
    }
}

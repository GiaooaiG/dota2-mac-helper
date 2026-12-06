# Changelog

All notable changes to this project will be documented in this file.

## [1.4.0] - Build 5

### Added
- **Custom target applications (`TargetAppRule`, `AppMatcher`, `FrontAppWatcher`, `ContentView`)**:
  - Added `TargetAppRule` (normalized lowercased & trimmed Bundle ID + display name, `Codable`/`Sendable`) and `AppMatcher.matchedAppName(..., customRules:)` with built-in Dota 2 priority over custom rules.
  - Added `AppState.customTargetApps`, `activeTargetAppName`, `addCustomTargetApp`, `removeCustomTargetApp`, and `FrontAppWatcher.refreshNow()` to support custom target applications alongside built-in Dota 2 in `仅 Dota 2 生效` scope.
  - Added an expandable target-apps panel in `ContentView` supporting adding from running `.regular` apps or manual Bundle ID entry, plus rule removal.
- **Global toggle hotkey (`HotkeyBinding`, `KeyboardInterceptor`, `ContentView`)**:
  - Added pure-Swift `HotkeyBinding` with validation (requiring Control, Option, or Command; rejecting bare keys, Shift-only, modifier-only keyCodes, Escape, and bare `Cmd+Q`), modifier-normalized matching, macOS symbol `displayString`, and strict `Codable` validation.
  - Added `AppState.toggleHotkey`, `isRecordingHotkey`, and `InterceptorConfig.needsTapActive` awareness (`shouldIntercept || toggleHotkey != nil`) so the global toggle hotkey remains active even when interception is suspended or `masterEnabled` is off.
  - Added pre-interception/pre-swap hotkey detection and paired `keyUp` swallowing in `EventTapEngine` wired to `AppState.masterEnabled.toggle()` via `AppCoordinator`.
  - Added a strict-concurrency-safe local `NSEvent` hotkey recorder row in `ContentView` with `Esc` cancel, validation feedback, and clear action, plus updated status/diagnostics output.
- **Core unit tests & version bump**:
  - Added `HotkeyBindingTests` and expanded `AppMatcherTests` and `SettingsSnapshotTests` (including v1.0–v1.3 backward-compatible JSON decoding and safe element-by-element array recovery).
  - Bumped `project.yml` to `1.4.0` (Build `5`).

## [1.3.0] - Build 4

### Added
- **Extended shortcut blocking (`Cmd+H/M` & `Cmd+Space`)**:
  - Added `blockCmdHM` and `blockCmdSpace` (default `false`) to `SettingsSnapshot`, `InterceptorConfig`, `AppState`, and `ContentView` with backward-compatible decoding for `v1.0`/`v1.1`/`v1.2` persisted settings.
  - Updated `ShortcutBlockerState.shouldSwallowKeyDown(...)` and added group-specific `clear(keyCodes:)` so toggling any shortcut group off in `EventTapEngine` clears only that group's tracked keys without disrupting others.
- **Native Launch at Login (`LaunchAtLoginService`)**:
  - Added `SMAppService.mainApp`-backed `LaunchAtLoginService` and `LaunchAtLoginStatus` (`.enabled`, `.requiresApproval`, `.disabled`, `.unavailable`), wired into `AppCoordinator` and `ContentView` with an inline「打开登录项设置」guidance action and friendly error feedback.
- **Diagnostics export, batch reset & UI polish (`ContentView`, `AppState`)**:
  - Added `AppState.resetToDefaults()` with an `isBatchUpdating` guard so resetting all settings triggers a single `UserDefaults` write and a single `onConfigChanged` sync.
  - Added「复制诊断信息」(with 2-second `"已复制"` feedback),「恢复默认」(with confirmation dialog), dimmed inactive feature rows (`masterEnabled == false`), `.accessibilityLabel` annotations on main controls, and wired the「关于」button to `NSApplication.shared.orderFrontStandardAboutPanel(nil)`.
- **Full macOS AppIcon asset set**:
  - Added all 10 RGBA macOS icon PNGs (`16x16` through `512x512@2x`) and mapped them in `Resources/Assets.xcassets/AppIcon.appiconset/Contents.json`.
- **Release automation & local build script**:
  - Added `.github/workflows/release.yml` (tag-triggered `v*.*.*` build, test, zip packaging, SHA-256 checksum, and GitHub Release creation).
  - Added executable `scripts/build.sh` (`debug`, `release`, `test`) supporting `DEVELOPMENT_TEAM` and `CODE_SIGN_IDENTITY` overrides.
- **Core unit tests & documentation**:
  - Expanded `ShortcutBlockerTests` and `SettingsSnapshotTests` to cover `Cmd+H/M`, `Cmd+Space`, group-selective `clear(keyCodes:)`, and legacy JSON compatibility.
  - Updated `README.md` with CI badge, release download & Gatekeeper tips, `./scripts/build.sh` signing guidance, monochrome status icon explanation, and Input Monitoring / Login Items troubleshooting.

### Removed
- Removed unused dead code (`permissionChecked`, `enableAll()`, `disableAllFeatures()`) from `AppState` and `DotaMacHelperApp`.

## [1.2.0] - Build 3

### Added
- **Structured OSLog logging** (`Sources/DotaMacHelper/Services/AppLogger.swift`): categorized `Logger` channels (`app`, `interceptor`, `permission`, `watcher`) for lifecycle, permission, idle suspension, timeout recovery, and wake health events without logging keystrokes.
- **Dedicated `.userInteractive` EventTap thread & engine** (`KeyboardInterceptor.swift`): isolated `EventTapEngine` on background `CFRunLoop` thread (`com.dotamac.helper.event-tap`) with lock-protected `InterceptorConfig` synchronization (`OSAllocatedUnfairLock`).
- **Idle tap suspension** (`InterceptorConfig.needsTapActive`): disables `CGEventTap` when `shouldIntercept` is `false` (after draining stuck keys) for zero idle CPU overhead on non-Dota keystrokes, and displays `待机中（已挂起）` in the menu bar popover.
- **macOS 15+ Input Monitoring guidance & `TapStartResult`**: `AccessibilityPermission` adds `CGPreflightListenEventAccess`, `CGRequestListenEventAccess`, and `Privacy_ListenEvent` settings navigation; `ContentView` surfaces an Input Monitoring hint card when Accessibility is granted but tap creation fails due to missing Input Monitoring.
- **System wake self-healing & adaptive lifecycle** (`AppCoordinator`): checks tap validity/enable state on `NSWorkspace.didWakeNotification` and restarts if unhealthy, listens to `com.apple.accessibility.api` distributed notifications, refreshes on popover `.onAppear`, only polls when permission or tap is inactive, and performs graceful `stop()` cleanup on `applicationWillTerminate(_:)`.

## [1.1.0] - Build 2

### Added
- Pure-Swift `DotaMacHelperCore` layer (`Sources/DotaMacHelper/Core/`) with zero AppKit/CoreGraphics dependencies and full `Sendable` conformance:
  - `KeyConstants.swift`: public modifier masks, device side masks, and virtual keycodes
  - `SettingsSnapshot.swift`: backward-compatible `SettingsSnapshot`, `ScopeMode`, and `InterceptorConfig`
  - `ModifierRemapper.swift`: side-aware modifier flag remapping and synthetic modifier tracking
  - `MediaKeyRemapper.swift`: holdable F1–F12 media key remapping and special keycode conversion (`0xA0` → F3, `0x83` → F4)
  - `ShortcutBlocker.swift`: paired Command+Q/W `keyDown`/`keyUp` swallowing state
  - `AppMatcher.swift`: case-insensitive Dota 2 bundle ID and process keyword matching
- Swift Package Manager support (`Package.swift`) and unit test suite (`Tests/DotaMacHelperCoreTests/`).
- Xcode unit test target (`DotaMacHelperTests`) and shared `DotaMacHelper` scheme in `project.yml`.
- GitHub Actions CI workflow (`.github/workflows/ci.yml`) running `swift test`, Debug `xcodebuild test`, and Release `DotaMacHelper.app` artifact packaging.

### Fixed
- **One-sided Cmd/Opt swap flag corruption**: swapping only left or right Command/Option no longer flips the opposite side's public modifier flags, and simultaneous multi-modifier presses accurately recompute `maskCommand` and `maskAlternate`.
- **Shift + swapped Cmd `flagsChanged` consistency**: `flagsChanged` events for non-swapped modifiers (e.g. Shift, Control, Caps Lock) now rewrite Command/Option flags when a swapped modifier is held.
- **Holdable F1–F12 keys & `fkeysAsStandard` toggle enforcement**: media key channel (`NX_SYSDEFINED` subtype 8) now checks `fkeysAsStandard`, leaves unmapped media key-up events untouched, emits paired press/release F-key events (with swapped modifier flags such as Alt+F1), and maps `0xA0`/`0x83` key events to F3/F4.
- **Paired Command+Q/W key-up swallowing**: swallowing `Cmd+Q`/`Cmd+W` `keyDown` now also swallows the corresponding `keyUp` even if Command is released first.
- **Stuck key prevention**: turning off the master switch, losing Dota 2 focus, disabling individual feature toggles, or stopping the interceptor immediately drains stuck synthetic modifiers and held F-keys and resets shortcut-blocking state.
- **Settings schema resilience**: `SettingsSnapshot` uses `decodeIfPresent` with per-field default fallbacks and safe `ScopeMode` fallback for forward/backward compatibility.
- **Headless XCTest startup**: `AppDelegate` skips `AppCoordinator.start()` when `XCTestConfigurationFilePath` is present so CI test runs do not block on Accessibility permission prompts.

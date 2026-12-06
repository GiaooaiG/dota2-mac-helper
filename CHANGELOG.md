# Changelog

All notable changes to this project will be documented in this file.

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

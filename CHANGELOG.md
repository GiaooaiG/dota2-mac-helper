# 更新日志

本文件记录 Dota Mac 助手各版本的重点变更。格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)。

## [1.4.0] - Build 5

### 新增
- **自定义目标应用列表**（`TargetAppRule`、`AppMatcher`、`FrontAppWatcher`、`ContentView`）：
  - 新增纯 Swift `TargetAppRule`（规范化去空格小写 Bundle ID 与显示名，严格 `Codable` / `Sendable`）与 `AppMatcher.matchedAppName(..., customRules:)`，优先匹配内置 Dota 2，再匹配自定义规则。
  - 在 `AppState` 新增 `customTargetApps`、`activeTargetAppName`、`addCustomTargetApp`、`removeCustomTargetApp`，并在规则变化或恢复默认时通过 `FrontAppWatcher.refreshNow()` 即时刷新前台判定。
  - 在 `ContentView`「生效范围」下新增可折叠「目标应用」管理面板，支持展示内置 `Dota 2`、从当前运行桌面应用一键添加、手动输入 Bundle ID 添加及删除自定义规则。
- **全局开关快捷键**（`HotkeyBinding`、`KeyboardInterceptor`、`ContentView`）：
  - 新增纯 Swift `HotkeyBinding`，内置组合键校验（必须包含 `⌃`/`⌥`/`⌘` 之一，屏蔽裸键、仅 `⇧`、修饰键本身、`Esc` 与 `⌘Q`）、修饰键掩码匹配及 `⌃⌥⇧⌘` 人类可读格式化展示。
  - 更新 `InterceptorConfig.needsTapActive` 为 `shouldIntercept || toggleHotkey != nil`，配置热键后在待机状态保持监听（面板显示「待机中（监听热键）」）。
  - 在 `EventTapEngine` 中于 `shouldIntercept` 短路与修饰键交换之前匹配物理组合键，忽略长按连发并成对吞掉 `keyDown`/`keyUp`，回调 `AppCoordinator` 切换总开关。
  - 在 `ContentView` 新增并发安全的局部 `NSEvent` 热键录制器（`Esc` 取消、非法组合提示、一键清除、录制期自动暂停冲突拦截，并在离开时清理监听器）。
- **测试与工程**：新增 `HotkeyBindingTests`，扩充 `AppMatcherTests` 与 `SettingsSnapshotTests`（含 v1.0–v1.3 旧 JSON 兼容与数组损坏项容错恢复），测试总数达 66 项；版本升级至 `1.4.0`（Build `5`）。

## [1.3.0] - Build 4

### 新增
- **扩展防误触快捷键**：在 `SettingsSnapshot`、`InterceptorConfig`、`AppState` 与 `ContentView` 中新增默认关闭的 `Cmd+H/M` 与 `Cmd+Space` 屏蔽开关，支持按开关组选择性清理 `ShortcutBlockerState` 且向后兼容旧版配置。
- **原生登录时自动启动**（`LaunchAtLoginService`）：封装 macOS 14+ 原生 `SMAppService.mainApp`，支持状态读取、错误友好提示以及 `.requiresApproval` 时一键跳转系统「登录项」设置。
- **UI/UX 打磨与诊断工具**（`ContentView`、`AppState`）：
  - 新增 `AppState.resetToDefaults()`（批处理守卫确保单次持久化与单次拦截线程同步）及带二次确认的「恢复默认」按钮。
  - 新增一键「复制诊断信息」（2 秒内“已复制”状态并在弹窗关闭时重置）、「关于」按钮接入标准面板、总开关关闭态功能区半透明弱化以及关键控件无障碍标签。
- **全套原生 macOS AppIcon**：生成并配置 10 个尺寸的 RGBA 透明圆角图标至 `Resources/Assets.xcassets/AppIcon.appiconset/`。
- **自动发版与本地脚本**：新增 tag 触发（`v*.*.*`）的 `.github/workflows/release.yml` 与本地构建脚本 `scripts/build.sh`（支持 `debug` / `release` / `test` 及自定义签名环境变量），优化 `ci.yml` 仅对 `master` push 与 `pull_request` 触发并启用 `concurrency` 防重复运行。
- **测试与文档**：扩充 `ShortcutBlockerTests` 与 `SettingsSnapshotTests`（达 54 项测试），完善 `README.md`；版本升级至 `1.3.0`（Build `4`）。

### 移除
- 清理 `AppState` 与 `DotaMacHelperApp` 中未使用的 `permissionChecked`、`enableAll()` 与 `disableAllFeatures()` 死代码。

## [1.2.0] - Build 3

### 新增
- **分类结构化日志**（`AppLogger`）：接入 `os.Logger`（`app` / `interceptor` / `permission` / `watcher`），记录生命周期、权限变化、挂起切换、超时恢复与唤醒检测（不记录敏感按键）。
- **专用高优先级 EventTap 线程与闲置挂起**（`KeyboardInterceptor`）：将 `CGEventTap` 移至独立 `.userInteractive` 后台 `CFRunLoop` 线程，通过 `OSAllocatedUnfairLock<InterceptorConfig>` 读取配置；非拦截态释放残留键后挂起 tap，日常零按键开销。
- **macOS 15+ 输入监控引导与自适应生命周期**：`AccessibilityPermission` 补充 `CGPreflightListenEventAccess` / `CGRequestListenEventAccess` 检测及「输入监控」设置跳转；取消永久 2 秒轮询，改为未就绪按需轮询 + `com.apple.accessibility.api` 通知 + `NSWorkspace.didWakeNotification` 唤醒自愈 + `applicationWillTerminate` 优雅清理，并对齐状态栏图标与弹窗状态显示。
- **版本与测试**：升级至 `1.2.0`（Build `3`），扩充配置测试至 47 项。

## [1.1.0] - Build 2

### 新增
- **纯 Swift Core 模块**（`Sources/DotaMacHelper/Core/`）：抽离零 AppKit/CoreGraphics 依赖、全 `Sendable` 的状态机与工具（`KeyConstants`、`SettingsSnapshot`、`ModifierRemapper`、`MediaKeyRemapper`、`ShortcutBlocker`、`AppMatcher`）。
- **测试与 macOS CI**：新增 `Package.swift`、`DotaMacHelperTests`（`project.yml`）与 `.github/workflows/ci.yml`（`macos-15` 执行 `swift test`、Xcode Debug 单元测试与 Release 产物打包上传），首批建立 46 项单元测试；版本升级至 `1.1.0`（Build `2`）。

### 修复
- **F1–F12 功能键开关与长按支持**：修复 `fkeysAsStandard` 开关未检查的缺陷；改为成对按下/抬起发送支持长按（如持续居中视角）并保留交换后的修饰键标志（如 `Alt+F1`）；补充 `0xA0`/`0x83` 特殊键码跟踪映射 F3/F4，且不再误吞未映射媒体键的抬起事件。
- **单侧/多修饰键互换与卡键修复**：单侧互换不再污染另一侧公开标志，多键同时按住准确重算 `maskCommand` / `maskAlternate`，按住交换修饰键再按 Shift 时同步更新 `flagsChanged`；并在切出应用、关闭开关或停止拦截时按侧释放合成键。
- **快捷键配对与配置兼容**：`Cmd+Q/W` 成对吞掉 `keyUp`；`SettingsSnapshot` 改用 `decodeIfPresent` 兜底字段并防止 `XCTest` 宿主启动系统权限弹窗。

## [1.0.0] - Build 1

### 新增
- 初始版本发布：基于 `MenuBarExtra` 与 `CGEventTap` 的 macOS 菜单栏工具（无 Dock 图标），支持屏蔽 `Command+Q/W`、左右 `Command ↔ Option` 互换、F1–F12 媒体键转标准功能键、仅 Dota 2 / 全局生效范围切换以及可访问性权限引导。

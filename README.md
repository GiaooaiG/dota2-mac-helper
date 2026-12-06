<div align="center">

<img src="Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="112" height="112" alt="Dota Mac 助手应用图标" />

# Dota Mac 助手

为 macOS 游玩 Dota 2 打造的轻量级菜单栏键盘拦截助手，无 Dock 图标、零第三方依赖、日常待机零按键开销。

[![CI](https://github.com/GiaooaiG/dota2-mac-helper/actions/workflows/ci.yml/badge.svg)](https://github.com/GiaooaiG/dota2-mac-helper/actions/workflows/ci.yml)
![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B-black?logo=apple)
![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-green)

</div>

---

## 功能特性

### 核心键位拦截（6 项独立开关）

| 功能 | 默认状态 | 说明 |
|---|---|---|
| **屏蔽 Command+Q / W** | 开启 | 防止团战误触退出游戏或关闭窗口，成对吞掉按键按下与抬起 |
| **屏蔽 Command+H / M** | 关闭 | 防止误触隐藏或最小化窗口 |
| **屏蔽 Command+Space** | 关闭 | 防止误触呼出 Spotlight 聚焦搜索导致游戏丢焦点 |
| **交换左 Command / Option** | 开启 | 左侧 `Win ↔ Alt` 互换，适配 PC 键位习惯（支持单侧独立开关与组合键标志同步） |
| **交换右 Command / Option** | 开启 | 右侧 `Win ↔ Alt` 互换 |
| **F1–F12 标准功能键** | 开启 | 屏蔽媒体键（含 HUD 弹窗），直接发送 F1–F12，支持长按保持与修饰键组合（如 `Alt+F1`） |

### 生效范围与自定义目标应用

- **仅 Dota 2 生效（默认）**：仅当目标应用位于前台时激活拦截，切出后自动释放任何按住的合成修饰键与 F 键并挂起拦截器。
- **全局生效**：在系统任何应用中保持拦截（会影响日常快捷操作，建议配合全局快捷键按需启停）。
- **自定义目标应用列表**：内置匹配 Dota 2（`com.valvesoftware.dota2` 及进程名兜底），并在弹窗内支持**从运行中应用一键添加**或**手动输入 Bundle ID** 扩展其他游戏/启动器。

### 快捷控制与系统稳定性

- **全局开关快捷键**：支持录制含 `⌃` / `⌥` / `⌘` 的组合键，在任意应用内一键启停总开关（待机时自动保持热键监听，无热键则彻底挂起）。
- **登录时自动启动**：基于 macOS 原生 `SMAppService` 注册登录项，支持系统登录项审批引导跳转。
- **专用高优先级线程 & 唤醒自愈**：`CGEventTap` 运行于独立 `.userInteractive` 后台 `CFRunLoop` 线程，避免 UI 卡顿触发系统超时；系统休眠唤醒后自动巡检重建。
- **一键诊断 & 批量恢复默认**：支持一键复制版本、权限与运行状态快照用于排错，以及二次确认后恢复默认设置。

---

## 安装与下载

### 方式一：下载 GitHub Releases / Actions 产物

1. 前往仓库 [Releases](https://github.com/GiaooaiG/dota2-mac-helper/releases)（或 [Actions](https://github.com/GiaooaiG/dota2-mac-helper/actions) 最新构建产物的 `DotaMacHelper-macos`）下载 `DotaMacHelper-<version>-macos.zip` 及对应的 `.sha256` 校验文件。
2. 校验并解压后，建议将 `DotaMacHelper.app` 拖入 `/Applications`（「应用程序」目录，原生登录自启功能要求应用位于标准应用目录）：

```bash
shasum -a 256 -c DotaMacHelper-v1.4.0-macos.zip.sha256
unzip DotaMacHelper-v1.4.0-macos.zip
```

3. 由于预构建产物未进行 Apple 公证，首次运行如遇 Gatekeeper 提示「无法验证开发者 / 已损坏」，可执行以下命令移除隔离属性后打开（或在「系统设置 > 隐私与安全」中点击「仍要打开」）：

```bash
xattr -dr com.apple.quarantine DotaMacHelper.app
```

---

## 本地构建与测试

### 环境要求

| 项 | 要求 |
|---|---|
| macOS | 14.0 (Sonoma) 及以上（兼容 15 Sequoia / 26 Tahoe） |
| Xcode | 15.0 及以上（需完整版 Xcode，非仅 Command Line Tools） |
| xcodegen | `brew install xcodegen` |
| 权限 | 可访问性（macOS 15+ 若提示还需授权「输入监控」） |

### 1. 安装依赖

```bash
# 从 App Store 安装完整 Xcode 后切换开发目录：
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer

# 安装 xcodegen
brew install xcodegen
```

### 2. 使用构建脚本（推荐）

```bash
# 构建 Debug / Release，或运行全量 SwiftPM + Xcode 单元测试
./scripts/build.sh debug
./scripts/build.sh release
./scripts/build.sh test
```

> **签名提示（保留 TCC 权限）**：默认脚本使用 `CODE_SIGN_IDENTITY="-"`（ad-hoc 签名），每次重新编译后 macOS 可能会要求重新授权「可访问性 / 输入监控」。若本机有开发者团队或本地自签名证书，可通过环境变量传入以保留系统权限：
>
> ```bash
> DEVELOPMENT_TEAM="YOUR_TEAM_ID" ./scripts/build.sh release
> # 或指定本地自签名证书名称：
> CODE_SIGN_IDENTITY="DotaMacHelper Local Signing" ./scripts/build.sh release
> ```

Release 构建产物位于 `build/DerivedData/Build/Products/Release/DotaMacHelper.app`。

### 3. 使用 Xcode 打开或仅跑核心测试

```bash
xcodegen generate
open DotaMacHelper.xcodeproj
```

在 Xcode 中选择 `DotaMacHelper` scheme，`Cmd+R` 运行或 `Cmd+U` 运行 `DotaMacHelperTests`。也可以直接用 SwiftPM 单独跑纯 Swift 核心状态机测试（无需 Xcode）：

```bash
swift test
```

---

## 首次运行与日常使用

1. 启动后，顶部菜单栏会出现单色模板手柄图标，App 不会出现在 Dock。
2. 点击图标 → 弹窗提示需要「可访问性」权限，点击「打开系统设置」前往 **系统设置 > 隐私与安全 > 可访问性**，允许并开启 `DotaMacHelper`。
3. 回到助手后权限卡片消失，状态栏图标随运行状态自动切换：
   - **实心手柄**（`gamecontroller.fill`）：正在积极拦截按键中
   - **空心手柄**（`gamecontroller`）：总开关已关闭，或处于「仅 Dota 2 生效」待机（无热键时自动挂起 EventTap）
   - **感叹号盾牌 / 三角**（`exclamationmark.shield` / `exclamationmark.triangle`）：需要「可访问性 / 输入监控」权限，或拦截器未成功启动
4. 打开「总开关」即可开始使用。

> macOS 15 (Sequoia) 起创建全局键盘拦截器可能还需要「输入监控」权限。若弹窗出现输入监控引导卡片，点击「请求授权」或「打开输入监控设置」并勾选 `DotaMacHelper`。

### 界面功能说明

- **总开关**：一键启停所有拦截；关闭后功能开关区域呈半透明弱化显示，并立刻释放所有处于按住状态的合成修饰键或 F 键。
- **目标应用面板**：在「生效范围」下展开「目标应用」，可保留内置 `Dota 2` 并随时从运行中应用或通过 Bundle ID 添加/移除自定义目标应用。
- **全局开关快捷键**：点击「录制」后按下含 `⌃` / `⌥` / `⌘` 的组合键即可绑定（按 `Esc` 取消录制；不支持单键、仅 `⇧`、修饰键本身、`Esc` 或 `⌘Q`）。录制期间会自动避让已有拦截。
- **复制诊断信息 & 恢复默认**：点击「复制诊断信息」可将状态快照复制到剪贴板；点击「恢复默认」经二次确认后一次性重置所有持久化配置。

---

## 架构概览与项目结构

项目采用 **纯 Swift Core 状态机 + macOS 原生桥接层** 双层结构，开启 `SWIFT_STRICT_CONCURRENCY: complete`：

- `Core/` 仅依赖 `Foundation`，全部类型实现 `Sendable`，通过 `SwiftPM` 与 `Xcode` 共享 66 项单元测试；
- `Services/` 与 `App/` 负责管理独立 `.userInteractive` 后台 `CFRunLoop` 线程上的 `CGEventTap`、权限自适应轮询、休眠唤醒自愈、`NSWorkspace` 前台监听与 `SMAppService` 登录自启；
- 配置通过 `OSAllocatedUnfairLock` 同步为不可变快照供拦截线程零阻塞读取，并采用向后兼容的 `JSON` 解码策略存储于 `UserDefaults`。

```text
dota2-mac-helper/
├── Package.swift                             # SwiftPM 配置（纯 Swift Core 模块与测试）
├── project.yml                               # xcodegen 配置（App + DotaMacHelperTests）
├── CHANGELOG.md                              # 中文版本更新日志
├── scripts/
│   └── build.sh                              # 本地构建与测试脚本（debug/release/test）
├── .github/workflows/
│   ├── ci.yml                                # CI（swift test + xcodebuild test/build + 产物上传）
│   └── release.yml                           # Tag 触发自动测试、打包与 GitHub Release 发布
├── Sources/DotaMacHelper/
│   ├── App/
│   │   └── DotaMacHelperApp.swift            # @main 入口 + AppCoordinator + AppDelegate
│   ├── Core/                                 # 纯 Swift 核心层（无 AppKit/CoreGraphics 依赖）
│   │   ├── AppMatcher.swift                  # Dota 2 及自定义目标应用规则匹配与规范化
│   │   ├── HotkeyBinding.swift               # 全局开关快捷键校验、匹配与显示模型
│   │   ├── KeyConstants.swift                # 虚拟键码与修饰键掩码常量
│   │   ├── MediaKeyRemapper.swift            # F1–F12 媒体键与特殊键（0xA0/0x83）重映射状态机
│   │   ├── ModifierRemapper.swift            # 左右 Command/Option 侧位修饰键互换与残留释放
│   │   ├── SettingsSnapshot.swift            # 向后兼容的持久化快照与拦截配置
│   │   └── ShortcutBlocker.swift             # Cmd+Q/W、Cmd+H/M、Cmd+Space 配对吞掉状态机
│   ├── Models/
│   │   └── AppState.swift                    # @Observable 全局状态 + 持久化 + 批量重置
│   ├── Services/
│   │   ├── AccessibilityPermission.swift     # 可访问性与输入监控权限检测及设置跳转
│   │   ├── AppLogger.swift                   # OSLog 分类日志
│   │   ├── FrontAppWatcher.swift             # 前台目标应用监听与即时刷新
│   │   ├── KeyboardInterceptor.swift         # 专用高优先级 EventTap 线程引擎与唤醒自愈
│   │   └── LaunchAtLoginService.swift        # 原生 SMAppService 登录自启封装
│   └── Views/
│       └── ContentView.swift                 # 菜单栏弹窗 UI、快捷键录制与诊断信息导出
├── Tests/DotaMacHelperCoreTests/             # Core 单元测试（66 项，SwiftPM & Xcode 共用）
└── Resources/
    ├── Info.plist                            # 由 xcodegen 生成
    ├── DotaMacHelper.entitlements            # 由 xcodegen 生成（非沙盒）
    └── Assets.xcassets/                      # 全尺寸原生 macOS AppIcon 图标集
```

---

## 隐私与安全说明

- **完全离线本地运行**：零网络请求、零遥测埋点，不向任何外部服务器发送数据。
- **不记录按键内容**：`EventTap` 仅在内存中对修饰键、功能键及拦截快捷键做实时判断；`OSLog` 与「复制诊断信息」仅记录开关状态、权限状态和版本号，绝不包含具体按键内容。
- **非沙盒原因**：系统级 `CGEventTap` 拦截无法在 App Sandbox 下运行，因此 entitlements 中声明 `com.apple.security.app-sandbox: false` 并启用 Hardened Runtime，全部源码公开可审、可自行编译或校验 Release `.sha256`。

---

## 自动发版（维护者）

推送符合 `v*.*.*` 格式的语义化标签即可触发 [release.yml](.github/workflows/release.yml) 在 `macos-15` 上执行全量测试、Release 构建、打包 `.zip` + `.sha256` 并自动发布 GitHub Release：

```bash
git tag v1.4.0
git push origin v1.4.0
```

---

## 已知限制

- 交换 Command/Option 在按键事件层生效，若已在「系统设置 > 键盘快捷键 > 修饰键」中改动物理修饰键映射，两者会叠加生效。
- F1–F12 媒体键转标准功能键为运行时拦截，不改写系统默认偏好设置（退出助手即恢复系统原行为）。
- Apple Silicon 机型默认映射标准 12 个 `NX_SYSDEFINED` 媒体键以及 `0xA0`（调度中心）→ `F3`、`0x83`（启动台）→ `F4`；部分机型上以系统快捷键触发的聚焦搜索 / 听写 / 勿扰键需视键盘固件/系统事件类型而定。
- 触控板 Force Touch 与常规鼠标操作不受影响；远程桌面（Screen Sharing）下部分 HID 级 event tap 可能不生效。

---

## 故障排查

**状态栏图标显示感叹号盾牌（`exclamationmark.shield`）**
→ 缺少「可访问性」或「输入监控」权限。前往 **系统设置 > 隐私与安全 > 可访问性 / 输入监控**，允许 `DotaMacHelper`。若因重新编译或替换 `.app` 导致旧授权失效，请先在列表中选中删除旧条目后再重新添加勾选（或使用固定签名证书构建）。

**macOS 15+ 已授予可访问性权限，但提示「可能需要输入监控权限」**
→ macOS Sequoia 及以上版本在 HID 层创建 `CGEventTap` 可能要求「输入监控」授权。点击弹窗提示卡中的「请求授权」或「打开输入监控设置」，勾选 `DotaMacHelper` 即可自动恢复。

**「登录时自动启动」开启失败或提示需要批准**
→ macOS `SMAppService` 要求应用位于 `/Applications`（「应用程序」）目录且为有效签名打包的 `.app`。请先将 `DotaMacHelper.app` 拖入「应用程序」再开启；若提示需要批准，点击弹窗内的「打开登录项设置」或前往 **系统设置 > 通用 > 登录项** 手动允许。

**打开了开关但按键没有生效**
→ 检查「生效范围」设置。若设为「仅 Dota 2 生效」，请确认 Dota 2（或已添加的自定义目标应用）处于前台，可点击「复制诊断信息」核对 `目标应用前台`、`EventTap` 状态和权限字段。

**长时间使用或休眠唤醒后拦截失效**
→ 系统高负载或休眠时可能会暂停 event tap，助手内置超时自动重启与 `didWakeNotification` 唤醒巡检恢复机制；若仍异常，点击底部「退出」后重新启动即可。

**Dota 2 或第三方启动器未能识别**
→ 内置支持 Steam 启动的 Dota 2（`com.valvesoftware.dota2` 及含 `dota2` 的进程名）。如使用自定义启动方式或想支持其他游戏，展开弹窗内的「目标应用」面板，从运行中应用一键添加或手动输入其 Bundle ID 即可。

---

## AI 辅助开发

- 初始版本与架构原型：`openCode` + `oh-my-openagent`
- 后续缺陷修复、线程引擎重构、测试与 CI/CD 持续演进：Antigravity（Reviewer + Subagent 协同迭代）

## License

[MIT](LICENSE)

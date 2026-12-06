# Dota Mac 助手

[![CI](https://github.com/GiaooaiG/dota2-mac-helper/actions/workflows/ci.yml/badge.svg)](https://github.com/GiaooaiG/dota2-mac-helper/actions/workflows/ci.yml)

为 Mac 玩 Dota 2 设计的键盘拦截工具，解决 macOS 上键位习惯冲突：

- **屏蔽 Command+Q/W** — 防止误触退出游戏/关闭窗口
- **屏蔽 Command+H/M** — 防止误触隐藏/最小化窗口（默认关闭，按需开启）
- **屏蔽 Command+Space** — 防止误触呼出聚焦搜索（默认关闭，按需开启）
- **交换左 Command / Option** — 左侧 Win ↔ Alt 互换（适配 PC 键盘习惯）
- **交换右 Command / Option** — 右侧 Win ↔ Alt 互换
- **F1-F12 标准功能键** — 屏蔽媒体键，F1-F12 直接发送按键
- **生效范围切换 & 自定义目标应用** — 支持仅 Dota 2 / 全局生效，并可添加自定义目标应用（支持从运行中应用选择或手动输入 Bundle ID）
- **全局开关快捷键** — 自定义含 `⌃`/`⌥`/`⌘` 的全局快捷键，在任何界面一键开启/关闭总开关（待机时自动维持热键监听）
- **登录时自动启动** — 基于 macOS 原生 `SMAppService` 的开机自启与登录项快捷引导
- **一键复制诊断信息 & 恢复默认** — 快速导出版本、权限与拦截器状态用于排查，支持确认后恢复默认配置
- **闲置挂起与休眠自愈** — 非拦截时段自动挂起 `CGEventTap` 零空闲开销，系统唤醒自动检测并恢复拦截器
- **完整 macOS 应用图标** — 内置全尺寸原生 `AppIcon` 图标集

状态栏控件，不显示 Dock 图标。

---

## 安装与下载

### 方式一：下载 GitHub Releases / Actions 构建产物

1. 前往仓库 [Releases](https://github.com/GiaooaiG/dota2-mac-helper/releases)（或 Actions 最新构建产物）下载 `DotaMacHelper-<version>-macos.zip` 及对应的 `.sha256` 校验文件。
2. 校验并解压压缩包，建议将 `DotaMacHelper.app` 拖入 `/Applications`（「应用程序」目录，原生登录自启功能要求应用位于标准应用目录）：

```bash
shasum -a 256 -c DotaMacHelper-v1.4.0-macos.zip.sha256
unzip DotaMacHelper-v1.4.0-macos.zip
```

3. 由于预构建产物未进行 Apple 公证，首次运行如遇 Gatekeeper 提示「无法验证开发者 / 已损坏」，可执行以下命令移除隔离属性后打开（或在「系统设置 > 隐私与安全」中点击「仍要打开」）：

```bash
xattr -dr com.apple.quarantine DotaMacHelper.app
```

---

## 环境要求（本地源码构建）

| 项 | 要求 |
|---|---|
| macOS | 14.0 (Sonoma) 及以上（推荐 15 Sequoia / 26 Tahoe） |
| Xcode | 15.0 及以上（完整版，不是 Command Line Tools） |
| xcodegen | `brew install xcodegen` |
| 权限 | 可访问性（macOS 15+ 若提示还需授权「输入监控」） |

## 本地构建步骤

### 1. 安装依赖

```bash
# 从 App Store 安装完整 Xcode，然后：
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer

# 安装 xcodegen
brew install xcodegen
```

### 2. 使用构建脚本（推荐）

```bash
# 构建 Debug / Release，或运行全部 SwiftPM + Xcode 单元测试
./scripts/build.sh debug
./scripts/build.sh release
./scripts/build.sh test
```

> **签名提示（保留 TCC 权限）**：默认脚本使用 `CODE_SIGN_IDENTITY="-"`（ad-hoc 签名），每次重新编译后 macOS 可能会要求重新授权「可访问性 / 输入监控」。若本机有开发者团队或自建本地代码签名证书，可传入 `DEVELOPMENT_TEAM` 或固定 `CODE_SIGN_IDENTITY` 以保留系统权限：
>
> ```bash
> DEVELOPMENT_TEAM="YOUR_TEAM_ID" ./scripts/build.sh release
> # 或指定本地自签名证书名称：
> CODE_SIGN_IDENTITY="DotaMacHelper Local Signing" ./scripts/build.sh release
> ```

Release 构建产物位于 `build/DerivedData/Build/Products/Release/DotaMacHelper.app`。

### 3. 手动用 Xcode 打开

```bash
xcodegen generate
open DotaMacHelper.xcodeproj
```

在 Xcode 里选择 `DotaMacHelper` scheme，`Cmd+R` 运行或 `Cmd+U` 运行单元测试。也可使用 SwiftPM 单独运行纯 Swift 核心逻辑测试：

```bash
swift test
```

---

## 首次运行

1. 启动后状态栏出现单色模板手柄图标（`gamecontroller`）
2. 点击图标 → 弹窗提示需要「可访问性」权限
3. 点「打开系统设置」→ 系统设置 > 隐私与安全 > 可访问性
4. 找到 `DotaMacHelper`，打开开关
5. 回到助手，权限卡片消失，状态栏图标按当前状态切换：
   - **实心手柄**（`gamecontroller.fill`）：正在积极拦截中
   - **空心手柄**（`gamecontroller`）：总开关已关闭，或处于「仅 Dota 2 生效」待机（已挂起 EventTap）
   - **感叹号盾牌 / 三角**（`exclamationmark.shield` / `exclamationmark.triangle`）：需要「可访问性 / 输入监控」权限，或拦截器未成功启动
6. 打开总开关，开始使用

> macOS 15 (Sequoia) 起创建全局键盘拦截器可能还需要「输入监控」权限。如果弹出输入监控引导卡片，点击「请求授权」或「打开输入监控设置」并勾选 `DotaMacHelper`。

## 使用

- **总开关**：一键启停所有拦截；关闭总开关后，功能列表会以半透明显示并立即释放任何按住的合成修饰键 / F 键
- **6 个功能开关**：独立控制 `Command+Q/W`、`Command+H/M`、`Command+Space`、左/右 `Command ↔ Option` 互换、以及 `F1-F12` 标准功能键
- **生效范围与自定义目标应用**：
  - `仅 Dota 2 生效`：默认在 Dota 2 在前台时拦截（非目标应用前台时自动挂起 EventTap；若已设置全局快捷键则保持热键监听）
  - `全局生效`：任何时候都拦截（会影响日常使用，谨慎开启）
  - **目标应用列表**：展开「目标应用」面板可从当前运行中的应用快速添加，或手动输入 Bundle ID 添加/移除自定义目标应用
- **系统与工具**：
  - **登录时自动启动**：通过 macOS 原生 `SMAppService` 注册登录项
  - **全局开关快捷键**：点击「录制」按下含 `⌃`/`⌥`/`⌘` 的组合键即可一键切换总开关（按 `Esc` 取消录制，不支持单键、仅 `⇧`、修饰键本身、`Esc` 或 `⌘Q`）
  - **复制诊断信息**：将版本、系统版本、权限、EventTap、目标应用、全局快捷键、登录自启及开关状态复制到剪贴板（不含任何敏感信息或按键记录）
  - **恢复默认**：弹出二次确认框后将所有开关、生效范围、自定义目标应用和全局快捷键重置为初始默认值

## 项目结构

```text
dota2-mac-helper/
├── Package.swift                             # SwiftPM 配置（纯 Swift Core 模块与测试）
├── project.yml                               # xcodegen 配置
├── CHANGELOG.md                              # 版本更新日志
├── scripts/
│   └── build.sh                              # 本地构建与测试脚本（debug/release/test）
├── .github/workflows/
│   ├── ci.yml                                # PR / Push CI（swift test + xcodebuild test/build）
│   └── release.yml                           # Tag 触发自动构建、校验与发布 GitHub Release
├── Sources/DotaMacHelper/
│   ├── App/
│   │   └── DotaMacHelperApp.swift            # @main 入口 + AppCoordinator + AppDelegate
│   ├── Core/                                 # 纯 Swift 核心层（无 AppKit/CG 依赖）
│   │   ├── AppMatcher.swift                  # Dota 2 及自定义目标应用 bundle id / 进程名匹配
│   │   ├── HotkeyBinding.swift               # 全局开关快捷键校验、匹配与显示模型
│   │   ├── KeyConstants.swift                # 键码与修饰键掩码常量
│   │   ├── MediaKeyRemapper.swift            # F1-F12 媒体键与特殊键重映射状态机
│   │   ├── ModifierRemapper.swift            # 左右 Command/Option 侧位修饰键互换状态机
│   │   ├── SettingsSnapshot.swift            # 向后兼容的设置快照与拦截配置
│   │   └── ShortcutBlocker.swift             # Cmd+Q/W、Cmd+H/M、Cmd+Space 配对吞掉状态机
│   ├── Models/
│   │   └── AppState.swift                    # @Observable 全局状态 + 持久化 + 批量重置
│   ├── Services/
│   │   ├── AccessibilityPermission.swift     # 可访问性与输入监控权限检测及设置跳转
│   │   ├── AppLogger.swift                   # OSLog 分类日志
│   │   ├── FrontAppWatcher.swift             # 前台应用检测（Dota 2 与自定义目标应用）
│   │   ├── KeyboardInterceptor.swift         # 专用高优先级 EventTap 线程引擎与唤醒自愈
│   │   └── LaunchAtLoginService.swift        # 原生 SMAppService 登录自启封装
│   └── Views/
│       └── ContentView.swift                 # 菜单栏弹窗 UI、快捷键录制与诊断信息导出
├── Tests/DotaMacHelperCoreTests/             # Core 单元测试（SwiftPM & Xcode 共用）
└── Resources/
    ├── Info.plist                            # 由 xcodegen 生成
    ├── DotaMacHelper.entitlements            # 由 xcodegen 生成（非沙盒）
    └── Assets.xcassets/                      # 原生 macOS AppIcon 图标集
```

## 技术说明

- **CGEventTap（专用后台线程）**：系统级键盘事件拦截运行在独立的 `.userInteractive` 后台 `CFRunLoop` 线程上，通过不可变配置快照同步，避免阻塞主线程
- **非沙盒**：CGEventTap 不支持沙盒，故 entitlements 中 `app-sandbox: false`
- **Hardened Runtime**：开启，符合现代 macOS 应用要求
- **MenuBarExtra**：SwiftUI 原生状态栏组件（macOS 14+）
- **LSUIElement**：`YES`，应用不显示在 Dock，只在状态栏
- **持久化**：UserDefaults，JSON 编码快照（向后兼容旧版配置字段）

## 已知限制

- 交换 Command/Option 仅在按键事件层面生效，系统设置里的「修饰键」自定义可能覆盖
- F1-F12 媒体键转标准功能键是运行时拦截，不修改系统设置（不运行助手时系统设置行为不变）
- 触控板的 Force Touch 等不受影响
- 远程桌面（Screen Sharing）下 event tap 可能不生效

## 故障排查

**状态栏图标显示感叹号盾牌（`exclamationmark.shield`）**
→ 缺少「可访问性」或「输入监控」权限。打开系统设置 > 隐私与安全 > 可访问性 / 输入监控，允许 `DotaMacHelper`。重新编译或替换 `.app` 后如权限失效，请先在列表中移除旧条目再重新勾选（或使用固定签名证书构建）。

**macOS 15+ 已授予可访问性权限，但弹窗提示「可能需要输入监控权限」**
→ macOS Sequoia 及以上版本在 HID 层创建 `CGEventTap` 需要「输入监控」授权。点击卡片中的「请求授权」或「打开输入监控设置」，勾选 `DotaMacHelper` 并重新开启即可。

**「登录时自动启动」开启失败或提示「需要在系统设置中批准」**
→ macOS `SMAppService` 要求应用位于 `/Applications`（「应用程序」）目录且具备有效代码签名（至少为打包完整的 `.app`）。请将 `DotaMacHelper.app` 拖入「应用程序」文件夹后重试；若系统提示需要批准，可点击弹窗内的「打开登录项设置」或前往「系统设置 > 通用 > 登录项」手动允许。

**打开了开关但按键没变化**
→ 检查「生效范围」。如果设为「仅 Dota 2 生效」，需先启动 Dota 2 并切到前台（可用弹窗内「复制诊断信息」确认 `Dota 2 前台` 与 `EventTap` 状态）。

**event tap 被系统禁用或休眠唤醒后失效**
→ 长时间无响应或系统休眠时系统可能禁用 event tap，内置超时自恢复与 `didWakeNotification` 唤醒健康检查会自动重连。如果仍无效，退出并重启助手。

**Dota 2 检测不到**
→ 确认是通过 Steam 启动的 Dota 2（bundle id: `com.valvesoftware.dota2`）。如果用了非标准启动方式，可暂时切换为「全局生效」测试。

## License

MIT

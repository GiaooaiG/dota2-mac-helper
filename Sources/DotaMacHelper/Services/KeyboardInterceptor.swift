@preconcurrency import CoreGraphics
import AppKit

/// 键盘拦截核心：CGEventTap 实现 4 大功能
///
/// 1. 屏蔽 Command+Q/W
/// 2. 交换左 Command/Option
/// 3. 交换右 Command/Option
/// 4. F1-F12 媒体键转标准功能键
///
/// 一个 event tap 同时监听：keyDown / keyUp / flagsChanged / NX_SYSDEFINED(14)
@MainActor
final class KeyboardInterceptor {
    private let state: AppState
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    private var modifierRemapper = ModifierRemapState()
    private var mediaRemapper = MediaKeyRemapperState()
    private var shortcutBlocker = ShortcutBlockerState()

    private var wasIntercepting = false
    private var lastSwapLeft = false
    private var lastSwapRight = false
    private var lastFKeysAsStandard = false
    private var lastBlockCmdQ = false

    /// 合成事件标记魔数：合成事件在 eventSourceUserData 字段写入此值，
    /// callback 检查到则跳过处理，防止「合成→回调→再合成」死循环。
    private static let synthMagic: Int64 = 0x444F54414D414348 // "DOTAMACH" ASCII

    init(state: AppState) {
        self.state = state
    }

    // MARK: - 启停

    func start() {
        guard eventTap == nil else { return }
        guard state.hasAccessibilityPermission else {
            state.isInterceptorActive = false
            return
        }

        // 监听：keyDown(1<<9) + keyUp(1<<10) + flagsChanged(1<<12) + NX_SYSDEFINED(1<<14)
        let mask = CGEventMask(
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue) |
            (1 << 14) // NX_SYSDEFINED，CGEventType 没有对应 case
        )

        let refcon = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,            // HID 层最早拦截点
            place: .headInsertEventTap,
            options: .defaultTap,           // 可拦截可修改
            eventsOfInterest: mask,
            callback: keyboardTapCallback,
            userInfo: refcon
        ) else {
            state.isInterceptorActive = false
            return
        }

        self.eventTap = tap
        let src = CFMachPortCreateRunLoopSource(nil, tap, 0)
        self.runLoopSource = src
        CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        state.isInterceptorActive = true
    }

    func stop() {
        drainAllStuckKeys(config: InterceptorConfig(
            shouldIntercept: false,
            blockCmdQ: false,
            swapLeftCmdOpt: false,
            swapRightCmdOpt: false,
            fkeysAsStandard: false
        ))
        wasIntercepting = false
        lastSwapLeft = false
        lastSwapRight = false
        lastFKeysAsStandard = false
        lastBlockCmdQ = false

        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let src = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes)
        }
        if let tap = eventTap {
            CFMachPortInvalidate(tap)
        }
        eventTap = nil
        runLoopSource = nil
        state.isInterceptorActive = false
    }

    // MARK: - 残留按键释放

    func releaseStuckKeysIfNeeded() {
        let config = state.interceptorConfig

        if !config.shouldIntercept {
            if wasIntercepting ||
                !modifierRemapper.activeSyntheticModifiers.isEmpty ||
                mediaRemapper.hasHeldFKeys ||
                !shortcutBlocker.swallowedKeyCodes.isEmpty {
                drainAllStuckKeys(config: config)
            }
            wasIntercepting = false
            lastSwapLeft = config.swapLeftCmdOpt
            lastSwapRight = config.swapRightCmdOpt
            lastFKeysAsStandard = config.fkeysAsStandard
            lastBlockCmdQ = config.blockCmdQ
            return
        }

        let drainLeft = lastSwapLeft && !config.swapLeftCmdOpt
        let drainRight = lastSwapRight && !config.swapRightCmdOpt
        if drainLeft || drainRight {
            emitModifierReleases(
                modifierRemapper.drainStuckModifiers(left: drainLeft, right: drainRight),
                config: config
            )
        }
        if lastFKeysAsStandard && !config.fkeysAsStandard {
            emitFKeyReleases(mediaRemapper.drainHeldFKeys())
        }
        if lastBlockCmdQ && !config.blockCmdQ {
            shortcutBlocker.reset()
        }

        wasIntercepting = true
        lastSwapLeft = config.swapLeftCmdOpt
        lastSwapRight = config.swapRightCmdOpt
        lastFKeysAsStandard = config.fkeysAsStandard
        lastBlockCmdQ = config.blockCmdQ
    }

    private func drainAllStuckKeys(config: InterceptorConfig) {
        emitModifierReleases(modifierRemapper.drainStuckModifiers(), config: config)
        emitFKeyReleases(mediaRemapper.drainHeldFKeys())
        shortcutBlocker.reset()
    }

    private func emitModifierReleases(_ keyCodes: [UInt16], config: InterceptorConfig) {
        guard !keyCodes.isEmpty else { return }
        let hidRaw = CGEventSource.flagsState(.hidSystemState).rawValue
        var logicalFlags = ModifierRemapper.swapFlags(
            hidRaw,
            swapLeft: config.shouldIntercept && config.swapLeftCmdOpt,
            swapRight: config.shouldIntercept && config.swapRightCmdOpt
        )

        for keyCode in keyCodes {
            logicalFlags = ModifierRemapper.clearModifierFlag(for: keyCode, in: logicalFlags)
            guard let synth = CGEvent(
                keyboardEventSource: nil,
                virtualKey: CGKeyCode(keyCode),
                keyDown: false
            ) else {
                continue
            }
            synth.type = .flagsChanged
            synth.flags = CGEventFlags(rawValue: logicalFlags)
            synth.setIntegerValueField(.eventSourceUserData, value: Self.synthMagic)
            synth.post(tap: .cgSessionEventTap)
        }
    }

    private func emitFKeyReleases(_ keyCodes: [UInt16]) {
        guard !keyCodes.isEmpty else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        for keyCode in keyCodes {
            guard let fUp = CGEvent(
                keyboardEventSource: source,
                virtualKey: CGKeyCode(keyCode),
                keyDown: false
            ) else {
                continue
            }
            fUp.setIntegerValueField(.eventSourceUserData, value: Self.synthMagic)
            fUp.post(tap: .cghidEventTap)
        }
    }

    // MARK: - 事件处理入口（由全局 C 回调调用）

    /// 非 @MainActor：C 回调入口。event tap 注册在 main run loop，callback 在 main thread。
    /// 用 MainActor.assumeIsolated 进入 MainActor，返回值仅为 Bool（Sendable）。
    nonisolated func handleEvent(
        proxy: CGEventTapProxy,
        type: CGEventType,
        event: CGEvent
    ) -> Unmanaged<CGEvent>? {
        // event tap 被系统禁用：同步立即重启（避免 Task 延迟期间的拦截空窗）
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            MainActor.assumeIsolated {
                if let tap = self.eventTap {
                    CGEvent.tapEnable(tap: tap, enable: true)
                    self.state.isInterceptorActive = CGEvent.tapIsEnabled(tap: tap)
                }
            }
            return Unmanaged.passUnretained(event)
        }

        let shouldPassThrough = MainActor.assumeIsolated {
            self.processEvent(type: type, event: event)
        }
        return shouldPassThrough ? Unmanaged.passUnretained(event) : nil
    }

    /// 返回 `true` 表示放行事件，返回 `false` 表示吞掉事件。
    @MainActor
    private func processEvent(type: CGEventType, event: CGEvent) -> Bool {
        // 快速短路 0：合成事件放行（防回环）
        let userData = event.getIntegerValueField(.eventSourceUserData)
        if userData == Self.synthMagic {
            return true
        }

        // 同步释放失焦/关闭开关时可能卡住的按键
        releaseStuckKeysIfNeeded()

        // 快速短路 1：未启用拦截
        let config = state.interceptorConfig
        guard config.shouldIntercept else {
            return true
        }

        // NX_SYSDEFINED (媒体键) — type.rawValue == 14
        if type.rawValue == 14 {
            return handleMediaKey(event: event, config: config)
        }

        switch type {
        case .keyDown, .keyUp:
            // 先修正逻辑修饰键 flags，确保 Cmd+Q/W 与 Dota2 Alt 组合键语义一致
            if config.swapLeftCmdOpt || config.swapRightCmdOpt {
                let swappedFlags = ModifierRemapper.swapFlags(
                    event.flags.rawValue,
                    swapLeft: config.swapLeftCmdOpt,
                    swapRight: config.swapRightCmdOpt
                )
                event.flags = CGEventFlags(rawValue: swappedFlags)
            }

            let rawKeyCode = event.getIntegerValueField(.keyboardEventKeycode)
            guard let keyCode = UInt16(exactly: rawKeyCode) else {
                return true
            }

            var effectiveKeyCode = keyCode
            if let fKeyCode = mediaRemapper.handleSpecialKey(
                keyCode: keyCode,
                isDown: type == .keyDown,
                enabled: config.fkeysAsStandard
            ) {
                event.setIntegerValueField(.keyboardEventKeycode, value: Int64(fKeyCode))
                effectiveKeyCode = fKeyCode
            }

            if type == .keyDown {
                if shortcutBlocker.shouldSwallowKeyDown(
                    keyCode: effectiveKeyCode,
                    flags: event.flags.rawValue,
                    blockCmdQW: config.blockCmdQ
                ) {
                    return false
                }
            } else {
                if shortcutBlocker.shouldSwallowKeyUp(keyCode: effectiveKeyCode) {
                    return false
                }
            }

        case .flagsChanged:
            if config.swapLeftCmdOpt || config.swapRightCmdOpt {
                let rawKeyCode = event.getIntegerValueField(.keyboardEventKeycode)
                guard let keyCode = UInt16(exactly: rawKeyCode) else {
                    return true
                }

                let action = modifierRemapper.handleFlagsChanged(
                    keyCode: keyCode,
                    rawFlags: event.flags.rawValue,
                    swapLeft: config.swapLeftCmdOpt,
                    swapRight: config.swapRightCmdOpt
                )

                switch action {
                case .synthesize(let dstKey, let isDown, let flags):
                    guard let synth = CGEvent(
                        keyboardEventSource: nil,
                        virtualKey: CGKeyCode(dstKey),
                        keyDown: isDown
                    ) else {
                        return false
                    }
                    synth.type = .flagsChanged
                    synth.flags = CGEventFlags(rawValue: flags)
                    synth.setIntegerValueField(.eventSourceUserData, value: Self.synthMagic)
                    synth.post(tap: .cgSessionEventTap)
                    return false
                case .rewriteFlags(let newFlags):
                    event.flags = CGEventFlags(rawValue: newFlags)
                    return true
                case .passThrough:
                    return true
                }
            }

        default:
            break
        }

        return true
    }

    // MARK: - 功能 4：F1-F12 媒体键转标准功能键

    /// 返回 `true` 表示放行事件，返回 `false` 表示吞掉事件。
    @MainActor
    private func handleMediaKey(event: CGEvent, config: InterceptorConfig) -> Bool {
        guard let nsEvent = NSEvent(cgEvent: event) else {
            return true
        }

        let action = mediaRemapper.handleMediaKey(
            subtype: nsEvent.subtype.rawValue,
            data1: nsEvent.data1,
            enabled: config.fkeysAsStandard
        )

        switch action {
        case .passThrough:
            return true
        case .swallow:
            return false
        case .emitFKey(let keyCode, let isDown):
            let source = CGEventSource(stateID: .hidSystemState)
            let swappedFlags = ModifierRemapper.swapFlags(
                event.flags.rawValue,
                swapLeft: config.swapLeftCmdOpt,
                swapRight: config.swapRightCmdOpt
            ) & PublicModifierMask.publicModifierMask

            if let fEvent = CGEvent(
                keyboardEventSource: source,
                virtualKey: CGKeyCode(keyCode),
                keyDown: isDown
            ) {
                fEvent.setIntegerValueField(.eventSourceUserData, value: Self.synthMagic)
                fEvent.flags = CGEventFlags(rawValue: swappedFlags)
                fEvent.post(tap: .cghidEventTap)
            }
            return false
        }
    }
}

// MARK: - 全局 C 回调（不捕获 context，通过 refcon 拿到实例）

private func keyboardTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo = userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let interceptor = Unmanaged<KeyboardInterceptor>.fromOpaque(userInfo).takeUnretainedValue()
    return interceptor.handleEvent(proxy: proxy, type: type, event: event)
}

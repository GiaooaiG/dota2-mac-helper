@preconcurrency import CoreFoundation
@preconcurrency import CoreGraphics
import AppKit
import os

/// 启动 EventTap 的结果
enum TapStartResult: Equatable, Sendable {
    case started
    case missingAccessibility
    case missingInputMonitoring
    case tapCreationFailed
}

private struct SendableRunLoop: @unchecked Sendable {
    let raw: CFRunLoop
}

private struct SendableThread: @unchecked Sendable {
    let raw: Thread
}

/// 键盘拦截协调器（MainActor）：管理后台拦截线程生命周期、配置同步与休眠唤醒自愈
@MainActor
final class KeyboardInterceptor {
    private let state: AppState
    private var engine: EventTapEngine?
    var onActivityChanged: (@MainActor () -> Void)?
    var onToggleMasterRequested: (@MainActor () -> Void)?

    init(state: AppState) {
        self.state = state
    }

    @discardableResult
    func start() -> TapStartResult {
        guard state.hasAccessibilityPermission else {
            state.isInterceptorActive = false
            state.needsInputMonitoringHint = false
            AppLogger.interceptor.debug("EventTap start skipped: missing Accessibility permission")
            onActivityChanged?()
            return .missingAccessibility
        }

        if let engine, engine.isRunning {
            updateConfig()
            state.isInterceptorActive = true
            state.needsInputMonitoringHint = false
            onActivityChanged?()
            return .started
        }

        if engine != nil {
            stop()
        }

        let newEngine = EventTapEngine(
            initialConfig: state.interceptorConfig,
            onUnexpectedStop: { [weak self] stoppedEngine in
                Task { @MainActor [weak self, weak stoppedEngine] in
                    guard let self, let stoppedEngine else { return }
                    self.handleUnexpectedTapStop(for: stoppedEngine)
                }
            },
            onToggleMasterRequested: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.onToggleMasterRequested?()
                }
            }
        )

        let result = newEngine.start()
        switch result {
        case .started:
            self.engine = newEngine
            state.isInterceptorActive = true
            state.needsInputMonitoringHint = false
        case .missingAccessibility:
            state.isInterceptorActive = false
            state.needsInputMonitoringHint = false
        case .missingInputMonitoring:
            state.isInterceptorActive = false
            state.needsInputMonitoringHint = true
        case .tapCreationFailed:
            state.isInterceptorActive = false
            state.needsInputMonitoringHint = false
        }

        onActivityChanged?()
        return result
    }

    func updateConfig() {
        let config = state.interceptorConfig
        engine?.updateConfig(config)
    }

    func stop() {
        guard let engine else {
            state.isInterceptorActive = false
            return
        }
        AppLogger.interceptor.info("Stopping EventTap")
        self.engine = nil
        engine.stop()
        state.isInterceptorActive = false
        onActivityChanged?()
    }

    func ensureHealthyAfterWake() {
        guard state.hasAccessibilityPermission else {
            AppLogger.interceptor.info("Wake health check: missing Accessibility permission, stopping EventTap")
            stop()
            return
        }

        guard let engine else {
            AppLogger.interceptor.info("Wake health check: EventTap not running, attempting start")
            _ = start()
            return
        }

        let checkedEngine = engine
        checkedEngine.checkHealth { [weak self, weak checkedEngine] healthy in
            Task { @MainActor [weak self, weak checkedEngine] in
                guard let self, let checkedEngine else { return }
                guard self.engine === checkedEngine else { return }
                guard self.state.hasAccessibilityPermission else {
                    self.stop()
                    return
                }
                if !healthy {
                    AppLogger.interceptor.warning("Wake health check failed; restarting EventTap")
                    self.stop()
                    _ = self.start()
                } else {
                    AppLogger.interceptor.info("Wake health check passed")
                }
            }
        }
    }

    private func handleUnexpectedTapStop(for stoppedEngine: EventTapEngine) {
        guard self.engine === stoppedEngine else { return }
        AppLogger.interceptor.warning("EventTap became inactive unexpectedly; cleaning up")
        stop()
    }
}

// MARK: - 独立 EventTap 线程引擎

/// 专职运行在 `.userInteractive` 后台 `CFRunLoop` 线程上的键盘拦截引擎。
/// 所有 `CGEventTap` 回调、修饰键/媒体键/快捷键状态机均仅在此线程访问。
private final class EventTapEngine: @unchecked Sendable {
    private struct LifecycleState: Sendable {
        var runLoop: SendableRunLoop?
        var tapThread: SendableThread?
        var isRunning: Bool = false
        var isStopRequested: Bool = false
        var hasWaitedForExit: Bool = false
        var startResult: TapStartResult?
    }

    private let configLock: OSAllocatedUnfairLock<InterceptorConfig>
    private let lifecycleLock = OSAllocatedUnfairLock(initialState: LifecycleState())
    private let startSemaphore = DispatchSemaphore(value: 0)
    private let exitSemaphore = DispatchSemaphore(value: 0)
    private let onUnexpectedStop: @Sendable (EventTapEngine) -> Void
    private let onToggleMasterRequested: @Sendable () -> Void

    // 以下状态仅在专用 EventTap 线程上独占读写
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var modifierRemapper = ModifierRemapState()
    private var mediaRemapper = MediaKeyRemapperState()
    private var shortcutBlocker = ShortcutBlockerState()
    private var swallowedHotkeyCode: UInt16? = nil

    private var wasIntercepting = false
    private var lastSwapLeft = false
    private var lastSwapRight = false
    private var lastFKeysAsStandard = false
    private var lastBlockCmdQ = false
    private var lastBlockCmdHM = false
    private var lastBlockCmdSpace = false
    private var lastToggleHotkey: HotkeyBinding? = nil

    /// 合成事件标记魔数：合成事件在 eventSourceUserData 字段写入此值，
    /// callback 检查到则跳过处理，防止「合成→回调→再合成」死循环。
    private static let synthMagic: Int64 = 0x444F54414D414348 // "DOTAMACH" ASCII

    init(
        initialConfig: InterceptorConfig,
        onUnexpectedStop: @escaping @Sendable (EventTapEngine) -> Void,
        onToggleMasterRequested: @escaping @Sendable () -> Void
    ) {
        self.configLock = OSAllocatedUnfairLock(initialState: initialConfig)
        self.onUnexpectedStop = onUnexpectedStop
        self.onToggleMasterRequested = onToggleMasterRequested
    }

    var isRunning: Bool {
        lifecycleLock.withLock { $0.isRunning }
    }

    func start() -> TapStartResult {
        let thread = Thread { [self] in
            self.runThread()
        }
        thread.name = "com.dotamac.helper.event-tap"
        thread.qualityOfService = .userInteractive

        let sendableThread = SendableThread(raw: thread)
        lifecycleLock.withLock {
            $0.tapThread = sendableThread
        }
        thread.start()
        startSemaphore.wait()

        return lifecycleLock.withLock { $0.startResult } ?? .tapCreationFailed
    }

    func updateConfig(_ config: InterceptorConfig) {
        configLock.withLock { $0 = config }

        let (runLoop, isRunning, isStopRequested) = lifecycleLock.withLock {
            ($0.runLoop, $0.isRunning, $0.isStopRequested)
        }
        guard isRunning, !isStopRequested, let runLoop else { return }

        CFRunLoopPerformBlock(runLoop.raw, CFRunLoopMode.commonModes.rawValue) { [weak self] in
            autoreleasepool {
                self?.applyConfigOnTapThread()
            }
        }
        CFRunLoopWakeUp(runLoop.raw)
    }

    func stop() {
        let (runLoop, tapThread) = lifecycleLock.withLock { state -> (SendableRunLoop?, SendableThread?) in
            state.isStopRequested = true
            return (state.runLoop, state.tapThread)
        }

        if let runLoop {
            CFRunLoopPerformBlock(runLoop.raw, CFRunLoopMode.commonModes.rawValue) {
                if let currentLoop = CFRunLoopGetCurrent() {
                    CFRunLoopStop(currentLoop)
                }
            }
            CFRunLoopStop(runLoop.raw)
            CFRunLoopWakeUp(runLoop.raw)
        }

        let isCurrentTapThread = (tapThread?.raw === Thread.current)
        let shouldWait = lifecycleLock.withLock { state -> Bool in
            guard !state.hasWaitedForExit && !isCurrentTapThread else { return false }
            state.hasWaitedForExit = true
            return true
        }
        if shouldWait {
            exitSemaphore.wait()
        }
    }

    func checkHealth(_ completion: @escaping @Sendable (Bool) -> Void) {
        let (runLoop, isRunning, isStopRequested) = lifecycleLock.withLock {
            ($0.runLoop, $0.isRunning, $0.isStopRequested)
        }
        guard isRunning, !isStopRequested, let runLoop else {
            completion(false)
            return
        }

        CFRunLoopPerformBlock(runLoop.raw, CFRunLoopMode.commonModes.rawValue) { [weak self] in
            autoreleasepool {
                guard let self else {
                    completion(false)
                    return
                }
                completion(self.isTapHealthyOnTapThread())
            }
        }
        CFRunLoopWakeUp(runLoop.raw)
    }

    // MARK: - Tap 线程主循环与生命周期

    private func runThread() {
        guard let runLoop = CFRunLoopGetCurrent() else {
            AppLogger.interceptor.error("Failed to acquire CFRunLoop on EventTap thread")
            lifecycleLock.withLock {
                $0.startResult = .tapCreationFailed
                $0.isRunning = false
                $0.tapThread = nil
            }
            startSemaphore.signal()
            exitSemaphore.signal()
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
            let hasInputMonitoring = AccessibilityPermission.checkInputMonitoring()
            let failureResult: TapStartResult = hasInputMonitoring ? .tapCreationFailed : .missingInputMonitoring
            AppLogger.interceptor.error(
                "CGEvent.tapCreate failed (inputMonitoring=\(hasInputMonitoring, privacy: .public), result=\(String(describing: failureResult), privacy: .public))"
            )
            lifecycleLock.withLock {
                $0.startResult = failureResult
                $0.isRunning = false
                $0.tapThread = nil
            }
            startSemaphore.signal()
            exitSemaphore.signal()
            return
        }

        let createdSource: CFRunLoopSource? = CFMachPortCreateRunLoopSource(nil, tap, 0)
        guard let source = createdSource else {
            AppLogger.interceptor.error("CFMachPortCreateRunLoopSource returned nil")
            CFMachPortInvalidate(tap)
            lifecycleLock.withLock {
                $0.startResult = .tapCreationFailed
                $0.isRunning = false
                $0.tapThread = nil
            }
            startSemaphore.signal()
            exitSemaphore.signal()
            return
        }

        self.eventTap = tap
        self.runLoopSource = source

        let initialConfig = configLock.withLock { $0 }
        self.wasIntercepting = initialConfig.shouldIntercept
        self.lastSwapLeft = initialConfig.swapLeftCmdOpt
        self.lastSwapRight = initialConfig.swapRightCmdOpt
        self.lastFKeysAsStandard = initialConfig.fkeysAsStandard
        self.lastBlockCmdQ = initialConfig.blockCmdQ
        self.lastBlockCmdHM = initialConfig.blockCmdHM
        self.lastBlockCmdSpace = initialConfig.blockCmdSpace
        self.lastToggleHotkey = initialConfig.toggleHotkey

        CFRunLoopAddSource(runLoop, source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: initialConfig.needsTapActive)

        let shouldSkipRunLoop = lifecycleLock.withLock { state -> Bool in
            if state.isStopRequested {
                return true
            }
            state.runLoop = SendableRunLoop(raw: runLoop)
            state.isRunning = true
            state.startResult = .started
            return false
        }

        AppLogger.interceptor.info(
            "EventTap started on dedicated thread (needsTapActive=\(initialConfig.needsTapActive, privacy: .public))"
        )
        startSemaphore.signal()

        if !shouldSkipRunLoop {
            CFRunLoopRun()
        }

        // CFRunLoopRun() 退出后立刻在 tap 线程清理残留按键与 MachPort 引用
        autoreleasepool {
            drainAllStuckKeys(config: InterceptorConfig(
                shouldIntercept: false,
                blockCmdQ: false,
                blockCmdHM: false,
                blockCmdSpace: false,
                swapLeftCmdOpt: false,
                swapRightCmdOpt: false,
                fkeysAsStandard: false
            ))
        }
        wasIntercepting = false
        lastSwapLeft = false
        lastSwapRight = false
        lastFKeysAsStandard = false
        lastBlockCmdQ = false
        lastBlockCmdHM = false
        lastBlockCmdSpace = false
        lastToggleHotkey = nil
        swallowedHotkeyCode = nil

        CGEvent.tapEnable(tap: tap, enable: false)
        CFRunLoopRemoveSource(runLoop, source, .commonModes)
        CFMachPortInvalidate(tap)
        self.eventTap = nil
        self.runLoopSource = nil

        let stoppedUnexpectedly = lifecycleLock.withLock { state -> Bool in
            let unexpected = !state.isStopRequested
            state.runLoop = nil
            state.tapThread = nil
            state.isRunning = false
            return unexpected
        }

        AppLogger.interceptor.info("EventTap thread stopped (unexpected=\(stoppedUnexpectedly, privacy: .public))")
        exitSemaphore.signal()

        if stoppedUnexpectedly {
            onUnexpectedStop(self)
        }
    }

    private func applyConfigOnTapThread() {
        let latestConfig = configLock.withLock { $0 }
        releaseStuckKeysIfNeeded(for: latestConfig)

        guard let tap = eventTap else { return }
        let currentlyEnabled = CGEvent.tapIsEnabled(tap: tap)
        let shouldEnable = latestConfig.needsTapActive

        if currentlyEnabled != shouldEnable {
            CGEvent.tapEnable(tap: tap, enable: shouldEnable)
            let actualEnabled = CGEvent.tapIsEnabled(tap: tap)
            if shouldEnable {
                if actualEnabled {
                    AppLogger.interceptor.info("EventTap resumed (active interception)")
                } else {
                    AppLogger.interceptor.error("Failed to resume EventTap")
                    onUnexpectedStop(self)
                }
            } else {
                AppLogger.interceptor.info("EventTap suspended (idle standby)")
            }
        }
    }

    private func isTapHealthyOnTapThread() -> Bool {
        guard let tap = eventTap else {
            return false
        }
        guard CFMachPortIsValid(tap) else {
            return false
        }
        let config = configLock.withLock { $0 }
        if config.needsTapActive && !CGEvent.tapIsEnabled(tap: tap) {
            return false
        }
        return true
    }

    // MARK: - 残留按键释放

    private func releaseStuckKeysIfNeeded(for config: InterceptorConfig) {
        if config.toggleHotkey == nil || config.toggleHotkey != lastToggleHotkey {
            swallowedHotkeyCode = nil
        }
        lastToggleHotkey = config.toggleHotkey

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
            lastBlockCmdHM = config.blockCmdHM
            lastBlockCmdSpace = config.blockCmdSpace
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
            shortcutBlocker.clear(keyCodes: [VirtualKey.q, VirtualKey.w])
        }
        if lastBlockCmdHM && !config.blockCmdHM {
            shortcutBlocker.clear(keyCodes: [VirtualKey.h, VirtualKey.m])
        }
        if lastBlockCmdSpace && !config.blockCmdSpace {
            shortcutBlocker.clear(keyCodes: [VirtualKey.space])
        }

        wasIntercepting = true
        lastSwapLeft = config.swapLeftCmdOpt
        lastSwapRight = config.swapRightCmdOpt
        lastFKeysAsStandard = config.fkeysAsStandard
        lastBlockCmdQ = config.blockCmdQ
        lastBlockCmdHM = config.blockCmdHM
        lastBlockCmdSpace = config.blockCmdSpace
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

    // MARK: - 事件处理入口（由全局 C 回调在专用 tap 线程调用）

    func handleEvent(
        proxy: CGEventTapProxy,
        type: CGEventType,
        event: CGEvent
    ) -> Unmanaged<CGEvent>? {
        autoreleasepool {
            // event tap 被系统禁用：仅在需要拦截时立即恢复（闲置挂起时不自动重新启用）
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                let config = configLock.withLock { $0 }
                let reason = (type == .tapDisabledByTimeout) ? "timeout" : "userInput"
                if config.needsTapActive, let tap = eventTap {
                    AppLogger.interceptor.warning("EventTap disabled by \(reason, privacy: .public); re-enabling")
                    CGEvent.tapEnable(tap: tap, enable: true)
                    if !CGEvent.tapIsEnabled(tap: tap) {
                        AppLogger.interceptor.error("Failed to re-enable EventTap after \(reason, privacy: .public)")
                        drainAllStuckKeys(config: InterceptorConfig(
                            shouldIntercept: false,
                            blockCmdQ: false,
                            blockCmdHM: false,
                            blockCmdSpace: false,
                            swapLeftCmdOpt: false,
                            swapRightCmdOpt: false,
                            fkeysAsStandard: false
                        ))
                        swallowedHotkeyCode = nil
                        onUnexpectedStop(self)
                    }
                } else {
                    AppLogger.interceptor.debug("EventTap disabled by \(reason, privacy: .public) while suspended; keeping disabled")
                }
                return Unmanaged.passUnretained(event)
            }

            let shouldPassThrough = processEvent(type: type, event: event)
            return shouldPassThrough ? Unmanaged.passUnretained(event) : nil
        }
    }

    /// 返回 `true` 表示放行事件，返回 `false` 表示吞掉事件。
    private func processEvent(type: CGEventType, event: CGEvent) -> Bool {
        // 快速短路 0：合成事件放行（防回环）
        let userData = event.getIntegerValueField(.eventSourceUserData)
        if userData == Self.synthMagic {
            return true
        }

        // 读取最新配置快照并同步释放失焦/关闭开关时可能卡住的按键
        let config = configLock.withLock { $0 }
        releaseStuckKeysIfNeeded(for: config)

        // 全局开关快捷键检测（在 shouldIntercept 短路与 swapFlags 之前执行）
        if let hotkey = config.toggleHotkey {
            if type == .keyDown || type == .keyUp {
                let rawKeyInt = event.getIntegerValueField(.keyboardEventKeycode)
                if let rawKeyCode = UInt16(exactly: rawKeyInt) {
                    if type == .keyDown {
                        if hotkey.matches(keyCode: rawKeyCode, rawModifiers: event.flags.rawValue) {
                            swallowedHotkeyCode = rawKeyCode
                            if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                                AppLogger.interceptor.info("Global toggle hotkey triggered (keyCode=\(rawKeyCode, privacy: .public))")
                                onToggleMasterRequested()
                            }
                            return false
                        }
                    } else if swallowedHotkeyCode == rawKeyCode {
                        swallowedHotkeyCode = nil
                        return false
                    }
                }
            }
        } else {
            swallowedHotkeyCode = nil
        }

        // 快速短路 1：未启用拦截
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
                    blockCmdQW: config.blockCmdQ,
                    blockCmdHM: config.blockCmdHM,
                    blockCmdSpace: config.blockCmdSpace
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

// MARK: - 全局 C 回调（不捕获 context，通过 refcon 拿到引擎实例）

private func keyboardTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let engine = Unmanaged<EventTapEngine>.fromOpaque(userInfo).takeUnretainedValue()
    return engine.handleEvent(proxy: proxy, type: type, event: event)
}

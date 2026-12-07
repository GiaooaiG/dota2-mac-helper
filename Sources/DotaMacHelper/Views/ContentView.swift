import AppKit
import SwiftUI

private struct RunningAppCandidate: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
}

@MainActor
@Observable
fileprivate final class HotkeyRecorder {
    var validationError: String? = nil
    @ObservationIgnored private var monitor: Any?

    func start(state: AppState) {
        stop(state: state)
        validationError = nil
        state.isRecordingHotkey = true

        let createdMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak state] event in
            let keyCode = event.keyCode
            let flags = event.modifierFlags
            var rawMods: UInt64 = 0
            if flags.contains(.control) { rawMods |= PublicModifierMask.maskControl }
            if flags.contains(.option) { rawMods |= PublicModifierMask.maskAlternate }
            if flags.contains(.shift) { rawMods |= PublicModifierMask.maskShift }
            if flags.contains(.command) { rawMods |= PublicModifierMask.maskCommand }

            let consumed = MainActor.assumeIsolated { () -> Bool in
                guard let self, let state, state.isRecordingHotkey else {
                    return false
                }
                if keyCode == VirtualKey.escape {
                    self.validationError = nil
                    self.stop(state: state)
                    return true
                }
                guard let binding = HotkeyBinding.validated(keyCode: keyCode, rawModifiers: rawMods) else {
                    self.validationError = "请使用含 ⌃/⌥/⌘ 的组合键（不支持 Esc 或 ⌘Q）"
                    return true
                }
                state.toggleHotkey = binding
                self.validationError = nil
                self.stop(state: state)
                return true
            }
            return consumed ? nil : event
        }

        if let createdMonitor {
            self.monitor = createdMonitor
        } else {
            state.isRecordingHotkey = false
        }
    }

    func stop(state: AppState) {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        if state.isRecordingHotkey {
            state.isRecordingHotkey = false
        }
    }
}

/// 菜单栏弹窗主界面
@MainActor
struct ContentView: View {
    @Environment(AppState.self) private var state
    @State private var showCopiedFeedback = false
    @State private var copyFeedbackTask: Task<Void, Never>?
    @State private var showResetConfirmation = false
    @State private var customBundleIdInput = ""
    @State private var hotkeyRecorder = HotkeyRecorder()

    var body: some View {
        @Bindable var state = state

        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(spacing: 12) {
                    if !state.hasAccessibilityPermission {
                        permissionCard
                    } else if state.needsInputMonitoringHint {
                        inputMonitoringCard
                    }
                    masterSection
                    featuresSection
                    scopeSection
                    systemSection
                    statusSection
                }
                .padding(12)
            }
            Divider()
            footer
        }
        .frame(width: 360, height: 600)
        .background(.regularMaterial)
        .onAppear {
            state.onRefreshRequested?()
        }
        .onDisappear {
            copyFeedbackTask?.cancel()
            copyFeedbackTask = nil
            showCopiedFeedback = false
            hotkeyRecorder.validationError = nil
            hotkeyRecorder.stop(state: state)
        }
        .confirmationDialog(
            "确认恢复默认设置？",
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("恢复默认", role: .destructive) {
                hotkeyRecorder.validationError = nil
                hotkeyRecorder.stop(state: state)
                state.resetToDefaults()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将重置总开关、所有功能开关、生效范围、自定义目标应用和全局快捷键为初始默认配置。")
        }
    }

    // MARK: - 顶部状态栏
    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: state.statusBarSymbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(statusColor)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text("Dota Mac 助手")
                    .font(.headline)
                Text(statusSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var statusColor: Color {
        if !state.hasAccessibilityPermission || state.needsInputMonitoringHint { return .orange }
        if !state.masterEnabled { return .secondary }
        if !state.isInterceptorActive { return .orange }
        if state.shouldIntercept { return .green }
        return .secondary
    }

    private var statusSubtitle: String {
        if !state.hasAccessibilityPermission { return "需要可访问性权限" }
        if state.needsInputMonitoringHint { return "可能需要输入监控权限" }
        if !state.masterEnabled { return "已关闭" }
        if !state.isInterceptorActive { return "拦截器未启动" }
        if state.shouldIntercept {
            if state.scope == .dotaOnly {
                return "运行中 · \(state.activeTargetAppName ?? "Dota 2")"
            }
            return "运行中 · \(state.scope.label)"
        }
        if state.scope == .dotaOnly && !state.isDota2Frontmost {
            return "待机 · 等待 Dota 2 启动"
        }
        return "待机"
    }

    // MARK: - 权限申请卡片
    private var permissionCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.shield.fill")
                .foregroundStyle(.orange)
                .font(.system(size: 20))
            VStack(alignment: .leading, spacing: 6) {
                Text("需要可访问性权限")
                    .font(.subheadline.bold())
                Text("键盘拦截功能需要授权。点击下方按钮，在系统设置中允许 DotaMacHelper。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    AccessibilityPermission.openSystemSettings()
                } label: {
                    Label("打开系统设置", systemImage: "gear")
                        .font(.caption)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .accessibilityLabel("打开可访问性系统设置")
            }
            Spacer()
        }
        .padding(10)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
    }

    private var inputMonitoringCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "keyboard.badge.ellipsis")
                .foregroundStyle(.orange)
                .font(.system(size: 20))
            VStack(alignment: .leading, spacing: 6) {
                Text("可能需要「输入监控」权限")
                    .font(.subheadline.bold())
                Text("macOS 15+ 创建键盘拦截器可能还需要「输入监控」权限。请在系统设置中允许 DotaMacHelper。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button {
                        AccessibilityPermission.requestInputMonitoring()
                        state.onRefreshRequested?()
                    } label: {
                        Label("请求授权", systemImage: "hand.raised")
                            .font(.caption)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .accessibilityLabel("请求输入监控权限")

                    Button {
                        AccessibilityPermission.openInputMonitoringSettings()
                    } label: {
                        Label("打开输入监控设置", systemImage: "gear")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityLabel("打开输入监控系统设置")
                }
            }
            Spacer()
        }
        .padding(10)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - 总开关
    private var masterSection: some View {
        @Bindable var state = state
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("总开关")
                    .font(.subheadline.bold())
                Text("关闭后所有拦截立即停止")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: $state.masterEnabled)
                .toggleStyle(.switch)
                .controlSize(.large)
                .labelsHidden()
                .accessibilityLabel("总开关")
        }
        .padding(.horizontal, 4)
    }

    // MARK: - 功能开关
    private var featuresSection: some View {
        @Bindable var state = state
        return VStack(alignment: .leading, spacing: 0) {
            Text("功能开关")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.bottom, 6)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                featureRow(
                    icon: "rectangle.slash",
                    color: .red,
                    title: "屏蔽 Command+Q/W",
                    desc: "防止误触退出/关闭窗口",
                    isOn: $state.blockCmdQ
                )
                Divider().padding(.vertical, 2)
                featureRow(
                    icon: "eye.slash",
                    color: .orange,
                    title: "屏蔽 Command+H/M",
                    desc: "防止误触隐藏/最小化窗口",
                    isOn: $state.blockCmdHM
                )
                Divider().padding(.vertical, 2)
                featureRow(
                    icon: "magnifyingglass",
                    color: .teal,
                    title: "屏蔽 Command+Space",
                    desc: "防止误触呼出聚焦搜索",
                    isOn: $state.blockCmdSpace
                )
                Divider().padding(.vertical, 2)
                featureRow(
                    icon: "arrow.left.arrow.right",
                    color: .blue,
                    title: "交换左 Command / Option",
                    desc: "左侧 Win ↔ Alt 互换",
                    isOn: $state.swapLeftCmdOpt
                )
                Divider().padding(.vertical, 2)
                featureRow(
                    icon: "arrow.left.arrow.right",
                    color: .blue,
                    title: "交换右 Command / Option",
                    desc: "右侧 Win ↔ Alt 互换",
                    isOn: $state.swapRightCmdOpt
                )
                Divider().padding(.vertical, 2)
                featureRow(
                    icon: "keyboard",
                    color: .purple,
                    title: "F1-F12 标准功能键",
                    desc: "屏蔽媒体键，F1-F12 直接发送按键",
                    isOn: $state.fkeysAsStandard
                )
            }
            .opacity(state.masterEnabled ? 1.0 : 0.55)
        }
    }

    private func featureRow(
        icon: String,
        color: Color,
        title: String,
        desc: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .frame(width: 22, height: 22)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline)
                Text(desc).font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .accessibilityLabel(title)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 4)
    }

    // MARK: - 生效范围与目标应用
    private var scopeSection: some View {
        @Bindable var state = state
        return VStack(alignment: .leading, spacing: 6) {
            Text("生效范围")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)
            Picker("", selection: $state.scope) {
                ForEach(ScopeMode.allCases, id: \.self) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel("生效范围")

            DisclosureGroup("目标应用（默认 Dota 2 + \(state.customTargetApps.count) 个自定义）") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Dota 2")
                                .font(.caption)
                            Text("com.valvesoftware.dota2")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("内置")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.secondary.opacity(0.12), in: Capsule())
                    }

                    ForEach(state.customTargetApps) { rule in
                        Divider()
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(rule.displayName)
                                    .font(.caption)
                                    .lineLimit(1)
                                Text(rule.bundleIdentifier)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                state.removeCustomTargetApp(bundleIdentifier: rule.bundleIdentifier)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("删除目标应用 \(rule.displayName)")
                        }
                    }

                    Divider()

                    Menu {
                        let candidates = runningCandidateApps
                        if candidates.isEmpty {
                            Text("暂无可添加的运行中应用")
                        } else {
                            ForEach(candidates) { candidate in
                                Button("\(candidate.name) (\(candidate.id))") {
                                    _ = state.addCustomTargetApp(
                                        bundleIdentifier: candidate.id,
                                        displayName: candidate.name
                                    )
                                }
                            }
                        }
                    } label: {
                        Label("从运行中应用添加", systemImage: "plus.app")
                            .font(.caption)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .menuStyle(.button)
                    .controlSize(.small)
                    .accessibilityLabel("从运行中应用添加")

                    HStack(spacing: 6) {
                        TextField("com.example.game", text: $customBundleIdInput)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption)
                            .onSubmit {
                                addManualTargetApp()
                            }
                            .accessibilityLabel("自定义应用 Bundle ID")
                        Button("添加") {
                            addManualTargetApp()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(TargetAppRule.normalized(bundleIdentifier: customBundleIdInput) == nil)
                        .accessibilityLabel("添加自定义目标应用")
                    }
                }
                .padding(.top, 6)
                .padding(.horizontal, 4)
            }
            .font(.caption)
            .padding(.horizontal, 4)
            .padding(.top, 2)
        }
    }

    private var runningCandidateApps: [RunningAppCandidate] {
        let ownBundleId = Bundle.main.bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let existingIds = Set(state.customTargetApps.map(\.bundleIdentifier))
        var seen = Set<String>()
        var result: [RunningAppCandidate] = []

        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular,
                  let rawBid = app.bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawBid.isEmpty else {
                continue
            }
            let lowerBid = rawBid.lowercased()
            if let ownBundleId, lowerBid == ownBundleId {
                continue
            }
            if AppMatcher.dotaBundleIds.contains(lowerBid) {
                continue
            }
            if existingIds.contains(lowerBid) {
                continue
            }
            guard seen.insert(lowerBid).inserted else {
                continue
            }
            let localized = app.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines)
            let displayName = (localized?.isEmpty == false) ? localized! : rawBid
            result.append(RunningAppCandidate(id: rawBid, name: displayName))
        }

        return result.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    private func addManualTargetApp() {
        if state.addCustomTargetApp(bundleIdentifier: customBundleIdInput, displayName: nil) {
            customBundleIdInput = ""
        }
    }

    // MARK: - 系统与工具
    private var systemSection: some View {
        let appState = state
        return VStack(alignment: .leading, spacing: 6) {
            Text("系统与工具")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)

            HStack(spacing: 10) {
                Image(systemName: "power.circle")
                    .foregroundStyle(.green)
                    .frame(width: 22, height: 22)
                    .background(.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
                VStack(alignment: .leading, spacing: 1) {
                    Text("登录时自动启动").font(.subheadline)
                    Text("开机登录后自动在状态栏运行")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle(
                    "",
                    isOn: Binding(
                        get: {
                            MainActor.assumeIsolated {
                                appState.launchAtLoginStatus == .enabled || appState.launchAtLoginStatus == .requiresApproval
                            }
                        },
                        set: { enabled in
                            MainActor.assumeIsolated {
                                appState.onToggleLaunchAtLogin?(enabled)
                            }
                        }
                    )
                )
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .accessibilityLabel("登录时自动启动")
            }
            .padding(.vertical, 2)
            .padding(.horizontal, 4)

            if state.launchAtLoginStatus == .requiresApproval {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(.orange)
                        .font(.caption)
                    Text("需要在系统设置「登录项」中允许运行")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("打开登录项设置") {
                        LaunchAtLoginService.openLoginItemsSettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .accessibilityLabel("打开登录项设置")
                }
                .padding(.horizontal, 4)
            }

            if let err = state.launchAtLoginError {
                Text(err)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }

            Divider().padding(.vertical, 2)

            HStack(spacing: 10) {
                Image(systemName: "command.square")
                    .foregroundStyle(.indigo)
                    .frame(width: 22, height: 22)
                    .background(.indigo.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
                VStack(alignment: .leading, spacing: 1) {
                    Text("全局开关快捷键").font(.subheadline)
                    Text(state.toggleHotkey?.displayString ?? "未设置")
                        .font(.caption2.monospaced())
                        .foregroundStyle(state.toggleHotkey != nil ? .primary : .secondary)
                }
                Spacer()
                if state.toggleHotkey != nil {
                    Button("清除") {
                        hotkeyRecorder.validationError = nil
                        hotkeyRecorder.stop(state: state)
                        state.toggleHotkey = nil
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityLabel("清除全局开关快捷键")
                }
                Button(state.isRecordingHotkey ? "按下组合键…" : "录制") {
                    if state.isRecordingHotkey {
                        hotkeyRecorder.validationError = nil
                        hotkeyRecorder.stop(state: state)
                    } else {
                        hotkeyRecorder.start(state: state)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel(state.isRecordingHotkey ? "取消录制全局开关快捷键" : "录制全局开关快捷键")
            }
            .padding(.vertical, 2)
            .padding(.horizontal, 4)

            if let validationError = hotkeyRecorder.validationError {
                Text(validationError)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }

            HStack(spacing: 8) {
                Button {
                    copyDiagnostics()
                } label: {
                    Label(
                        showCopiedFeedback ? "已复制" : "复制诊断信息",
                        systemImage: showCopiedFeedback ? "checkmark" : "doc.on.doc"
                    )
                    .font(.caption)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel(showCopiedFeedback ? "已复制诊断信息" : "复制诊断信息")

                Button {
                    showResetConfirmation = true
                } label: {
                    Label("恢复默认", systemImage: "arrow.counterclockwise")
                        .font(.caption)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel("恢复默认设置")
            }
            .padding(.horizontal, 4)
            .padding(.top, 2)
        }
    }

    // MARK: - 状态信息
    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("运行状态")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.bottom, 2)
                .padding(.horizontal, 4)
            statusRow(label: "目标应用前台", value: state.activeTargetAppName.map { "是（\($0)）" } ?? "否")
            statusRow(label: "拦截器", value: interceptorStatus)
            statusRow(label: "权限", value: state.hasAccessibilityPermission ? "已授权" : "未授权")
        }
    }

    private var interceptorStatus: String {
        if !state.hasAccessibilityPermission { return "未授权" }
        if state.needsInputMonitoringHint { return "需要输入监控" }
        if !state.masterEnabled { return "已关闭" }
        if !state.isInterceptorActive { return "已停止" }
        if state.isTapSuspended {
            return state.toggleHotkey != nil ? "待机中（监听热键）" : "待机中（已挂起）"
        }
        return "拦截中"
    }

    private func statusRow(label: String, value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.monospaced())
        }
        .font(.caption)
        .padding(.horizontal, 4)
    }

    // MARK: - 底部
    private var footer: some View {
        HStack {
            Button {
                NSApplication.shared.activate()
                NSApplication.shared.orderFrontStandardAboutPanel(nil)
            } label: {
                Label("关于", systemImage: "info.circle")
            }
            .buttonStyle(.plain)
            .font(.caption)
            .accessibilityLabel("关于 Dota Mac 助手")
            Spacer()
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label("退出", systemImage: "power")
                    .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
            .font(.caption)
            .accessibilityLabel("退出 Dota Mac 助手")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: - 诊断信息
    private func copyDiagnostics() {
        let text = buildDiagnosticsText()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)

        showCopiedFeedback = true
        copyFeedbackTask?.cancel()
        copyFeedbackTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            showCopiedFeedback = false
        }
    }

    private func buildDiagnosticsText() -> String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "unknown"
        let build = info?["CFBundleVersion"] as? String ?? "unknown"
        let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
        let inputMonitoringGranted = AccessibilityPermission.checkInputMonitoring()

        let enabledFeatures: [String] = [
            state.blockCmdQ ? "Cmd+Q/W" : nil,
            state.blockCmdHM ? "Cmd+H/M" : nil,
            state.blockCmdSpace ? "Cmd+Space" : nil,
            state.swapLeftCmdOpt ? "左Cmd/Opt互换" : nil,
            state.swapRightCmdOpt ? "右Cmd/Opt互换" : nil,
            state.fkeysAsStandard ? "F1-F12标准键" : nil,
        ].compactMap { $0 }

        return [
            "Dota Mac 助手 诊断信息",
            "版本: \(version) (Build \(build))",
            "系统: \(osVersion)",
            "可访问性权限: \(state.hasAccessibilityPermission ? "已授权" : "未授权")",
            "输入监控权限: \(inputMonitoringGranted ? "已授权" : "未授权") (提示: \(state.needsInputMonitoringHint ? "是" : "否"))",
            "EventTap: \(interceptorStatus) (active=\(state.isInterceptorActive), suspended=\(state.isTapSuspended))",
            "目标应用前台: \(state.activeTargetAppName.map { "是（\($0)）" } ?? "否")",
            "自定义目标应用: \(state.customTargetApps.count)",
            "全局开关快捷键: \(state.toggleHotkey?.displayString ?? "未设置")",
            "登录自启: \(state.launchAtLoginStatus.label)",
            "总开关: \(state.masterEnabled ? "开启" : "关闭")",
            "生效范围: \(state.scope.label)",
            "已启用功能: \(enabledFeatures.isEmpty ? "无" : enabledFeatures.joined(separator: ", "))",
        ].joined(separator: "\n")
    }
}

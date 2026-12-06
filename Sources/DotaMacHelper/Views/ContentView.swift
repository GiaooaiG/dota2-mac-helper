import AppKit
import SwiftUI

/// 菜单栏弹窗主界面
@MainActor
struct ContentView: View {
    @Environment(AppState.self) private var state
    @State private var showCopiedFeedback = false
    @State private var copyFeedbackTask: Task<Void, Never>?
    @State private var showResetConfirmation = false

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
        .frame(width: 350, height: 580)
        .background(.regularMaterial)
        .onAppear {
            state.onRefreshRequested?()
        }
        .onDisappear {
            copyFeedbackTask?.cancel()
            copyFeedbackTask = nil
            showCopiedFeedback = false
        }
        .confirmationDialog(
            "确认恢复默认设置？",
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("恢复默认", role: .destructive) {
                state.resetToDefaults()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将重置总开关、所有功能开关和生效范围为初始默认配置。")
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
        if state.shouldIntercept { return "运行中 · \(state.scope.label)" }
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

    // MARK: - 生效范围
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
            statusRow(label: "Dota 2 前台", value: state.isDota2Frontmost ? "是" : "否")
            statusRow(label: "拦截器", value: interceptorStatus)
            statusRow(label: "权限", value: state.hasAccessibilityPermission ? "已授权" : "未授权")
        }
    }

    private var interceptorStatus: String {
        if !state.hasAccessibilityPermission { return "未授权" }
        if state.needsInputMonitoringHint { return "需要输入监控" }
        if !state.masterEnabled { return "已关闭" }
        if !state.isInterceptorActive { return "已停止" }
        if state.isTapSuspended { return "待机中（已挂起）" }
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
            "Dota 2 前台: \(state.isDota2Frontmost ? "是" : "否")",
            "登录自启: \(state.launchAtLoginStatus.label)",
            "总开关: \(state.masterEnabled ? "开启" : "关闭")",
            "生效范围: \(state.scope.label)",
            "已启用功能: \(enabledFeatures.isEmpty ? "无" : enabledFeatures.joined(separator: ", "))",
        ].joined(separator: "\n")
    }
}

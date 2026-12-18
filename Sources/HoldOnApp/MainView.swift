import AppKit
import HoldOnCore
import SwiftUI
import UniformTypeIdentifiers

struct MainView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(spacing: 0) {
            topHeaderBar
            Rectangle()
                .fill(HoldOnTheme.borderSubtle)
                .frame(height: 1)

            bannerSection

            Group {
                switch viewModel.activeTab {
                case .queue:
                    queueWorkspace
                case .logs:
                    logsWorkspace
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle()
                .fill(HoldOnTheme.borderSubtle)
                .frame(height: 1)
            footerBar
        }
        .background(HoldOnTheme.bgPage)
        .confirmationDialog(
            "确定要全部还原并停用服务吗？",
            isPresented: $viewModel.showRestoreConfirm,
            titleVisibility: .visible
        ) {
            Button("全部还原回系统登录项并停用", role: .destructive) {
                viewModel.restoreAllAndUninstall()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("这会把延迟列表中的所有应用加回 macOS「系统登录项」，并移除 HoldOn 的开机启动配置。")
        }
    }

    // MARK: - 54pt Single-Row Minimalist Header
    private var topHeaderBar: some View {
        HStack(spacing: 16) {
            // Left: Brand
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(HoldOnTheme.inkBlack)
                        .frame(width: 22, height: 22)
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(HoldOnTheme.inkInverse)
                }
                Text("HoldOn")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(HoldOnTheme.inkPrimary)
                    .tracking(-0.2)
            }

            Spacer(minLength: 12)

            // Center: Segmented Capsule Nav
            HStack(spacing: 3) {
                ForEach(HoldOnTab.allCases, id: \.self) { tab in
                    let isActive = viewModel.activeTab == tab
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            viewModel.activeTab = tab
                            if tab == .logs {
                                viewModel.reloadLog()
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(tab.rawValue)
                                .font(.system(size: 12, weight: isActive ? .medium : .regular))
                                .foregroundStyle(isActive ? HoldOnTheme.inkBlack : HoldOnTheme.inkSecondary)
                            if tab == .queue && !viewModel.config.items.isEmpty {
                                Text("\(viewModel.config.items.count)")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(isActive ? HoldOnTheme.inkSecondary : HoldOnTheme.inkMuted)
                            }
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 26)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isActive ? HoldOnTheme.bgPage : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3.5)
            .background(
                Capsule(style: .continuous)
                    .fill(HoldOnTheme.bgTrack)
            )

            Spacer(minLength: 12)

            // Right: Status Pill (App Mana style)
            HStack(spacing: 7) {
                Circle()
                    .fill(viewModel.isAgentInstalled ? HoldOnTheme.stateGreenFg : HoldOnTheme.inkIdle)
                    .frame(width: 6, height: 6)
                Text(viewModel.isAgentInstalled ? "开机服务已启用" : "开机服务未启用")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(HoldOnTheme.inkPrimary)
                    .lineLimit(1)
                Button(viewModel.isAgentInstalled ? "停用" : "启用") {
                    viewModel.setAgentEnabled(!viewModel.isAgentInstalled)
                }
                .buttonStyle(HoldOnPillActionButtonStyle())
            }
            .padding(.leading, 11)
            .padding(.trailing, 4)
            .frame(height: 28)
            .background(
                Capsule(style: .continuous)
                    .fill(HoldOnTheme.bgTrack)
            )
        }
        .padding(.horizontal, 20)
        .frame(height: 54)
        .background(HoldOnTheme.bgHeader)
    }

    // MARK: - Inline Feedback Banner
    @ViewBuilder
    private var bannerSection: some View {
        if let err = viewModel.errorBanner {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(HoldOnTheme.stateRedFg)
                Text(err)
                    .font(.system(size: 12))
                    .foregroundStyle(HoldOnTheme.stateRedFg)
                    .lineLimit(2)
                Spacer()
                Button("关闭") { viewModel.errorBanner = nil }
                    .buttonStyle(HoldOnGhostButtonStyle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: HoldOnTheme.radiusStrip, style: .continuous)
                    .fill(HoldOnTheme.stateRedBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: HoldOnTheme.radiusStrip, style: .continuous)
                            .stroke(HoldOnTheme.stateRedFg.opacity(0.22), lineWidth: 1)
                    )
            )
            .padding(.horizontal, 20)
            .padding(.top, 14)
        } else if let msg = viewModel.statusBanner {
            HStack(spacing: 8) {
                Circle()
                    .fill(HoldOnTheme.stateGreenFg)
                    .frame(width: 6, height: 6)
                Text(msg)
                    .font(.system(size: 12))
                    .foregroundStyle(HoldOnTheme.stateGreenFg)
                    .lineLimit(1)
                Spacer()
                Button("关闭") { viewModel.statusBanner = nil }
                    .buttonStyle(HoldOnGhostButtonStyle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: HoldOnTheme.radiusStrip, style: .continuous)
                    .fill(HoldOnTheme.stateGreenBg)
            )
            .padding(.horizontal, 20)
            .padding(.top, 14)
        }
    }

    // MARK: - Queue Workspace
    private var queueWorkspace: some View {
        VStack(spacing: 16) {
            timingStrip

            HStack(alignment: .top, spacing: 16) {
                delayedListCard
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                systemLoginItemsCard
                    .frame(width: 316)
                    .frame(maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    // MARK: - Compact Timing Strategy Strip
    private var timingStrip: some View {
        HStack(spacing: 16) {
            HStack(spacing: 8) {
                Text("开机后等待")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(HoldOnTheme.inkSecondary)
                Stepper(
                    value: Binding(
                        get: { Int(viewModel.config.initialDelaySeconds.rounded()) },
                        set: {
                            viewModel.config.initialDelaySeconds = Double($0)
                            viewModel.persistConfig()
                        }
                    ),
                    in: 0...120,
                    step: 1
                ) {
                    Text("\(Int(viewModel.config.initialDelaySeconds.rounded())) 秒")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(HoldOnTheme.inkPrimary)
                        .monospacedDigit()
                        .frame(minWidth: 38, alignment: .trailing)
                }
                .controlSize(.small)
            }

            Rectangle()
                .fill(HoldOnTheme.borderCard)
                .frame(width: 1, height: 14)

            HStack(spacing: 8) {
                Text("应用间隔")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(HoldOnTheme.inkSecondary)
                Stepper(
                    value: Binding(
                        get: { viewModel.config.intervalSeconds },
                        set: {
                            viewModel.config.intervalSeconds = (Double($0) * 10).rounded() / 10
                            viewModel.persistConfig()
                        }
                    ),
                    in: 0...10,
                    step: 0.2
                ) {
                    Text(String(format: "%.1f 秒", viewModel.config.intervalSeconds))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(HoldOnTheme.inkPrimary)
                        .monospacedDigit()
                        .frame(minWidth: 42, alignment: .trailing)
                }
                .controlSize(.small)
            }

            Rectangle()
                .fill(HoldOnTheme.borderCard)
                .frame(width: 1, height: 14)

            Toggle(isOn: Binding(
                get: { viewModel.config.launchInBackground },
                set: {
                    viewModel.config.launchInBackground = $0
                    viewModel.persistConfig()
                }
            )) {
                Text("后台静默打开（不抢焦点）")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(HoldOnTheme.inkPrimary)
            }
            .toggleStyle(.checkbox)
            .controlSize(.small)

            Spacer()

            Text("平时 0 内存常驻")
                .font(.system(size: 11.5))
                .foregroundStyle(HoldOnTheme.inkMuted)
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .background(
            RoundedRectangle(cornerRadius: HoldOnTheme.radiusStrip, style: .continuous)
                .fill(HoldOnTheme.bgHeader)
                .overlay(
                    RoundedRectangle(cornerRadius: HoldOnTheme.radiusStrip, style: .continuous)
                        .stroke(HoldOnTheme.borderCard, lineWidth: 1)
                )
        )
    }

    // MARK: - Left Card: Delayed Launch List
    private var delayedListCard: some View {
        VStack(spacing: 0) {
            // Card Header
            HStack(spacing: 8) {
                Text("延迟启动列表")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(HoldOnTheme.inkPrimary)

                Text("\(viewModel.config.items.count)")
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(HoldOnTheme.inkSecondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(
                        Capsule(style: .continuous)
                            .fill(HoldOnTheme.bgTrack)
                    )

                if !viewModel.config.items.isEmpty {
                    Text("· 按序依次启动")
                        .font(.system(size: 11.5))
                        .foregroundStyle(HoldOnTheme.inkMuted)
                }

                Spacer()

                Button {
                    viewModel.addAppsViaOpenPanel()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                        Text("添加应用")
                    }
                }
                .buttonStyle(HoldOnPrimaryButtonStyle(compact: true))
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(HoldOnTheme.bgHeader)

            Rectangle()
                .fill(HoldOnTheme.borderSubtle)
                .frame(height: 1)

            // Card Body
            if viewModel.config.items.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "tray.and.arrow.down")
                        .font(.system(size: 26, weight: .light))
                        .foregroundStyle(HoldOnTheme.inkIdle)
                    Text("还没有添加延迟启动的应用")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(HoldOnTheme.inkPrimary)
                    Text("从右侧「系统登录项」一键移入，或直接把 .app 拖到这里")
                        .font(.system(size: 12))
                        .foregroundStyle(HoldOnTheme.inkSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(viewModel.config.items.enumerated()), id: \.element.id) { index, item in
                            delayedItemRow(item: item, index: index, total: viewModel.config.items.count)
                            if index < viewModel.config.items.count - 1 {
                                Rectangle()
                                    .fill(HoldOnTheme.borderSubtle)
                                    .frame(height: 1)
                                    .padding(.leading, 14)
                            }
                        }
                    }
                }
            }
        }
        .background(HoldOnTheme.bgPage)
        .clipShape(RoundedRectangle(cornerRadius: HoldOnTheme.radiusCard, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: HoldOnTheme.radiusCard, style: .continuous)
                .stroke(
                    viewModel.isDropTargeted ? HoldOnTheme.borderDropActive : HoldOnTheme.borderCard,
                    style: viewModel.isDropTargeted
                        ? StrokeStyle(lineWidth: 1.5, dash: [5])
                        : StrokeStyle(lineWidth: 1)
                )
        )
        .onDrop(of: [.fileURL], isTargeted: $viewModel.isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
    }

    private func delayedItemRow(item: DelayedAppItem, index: Int, total: Int) -> some View {
        let isHovered = viewModel.hoveredDelayedID == item.id
        return HStack(spacing: 10) {
            Text(String(format: "%02d", index + 1))
                .font(.system(size: 11, weight: .regular, design: .monospaced))
                .foregroundStyle(HoldOnTheme.inkMuted)
                .frame(width: 20, alignment: .leading)

            Toggle("", isOn: Binding(
                get: { item.enabled },
                set: { _ in viewModel.toggleItemEnabled(item) }
            ))
            .labelsHidden()
            .toggleStyle(.checkbox)
            .controlSize(.small)

            Image(nsImage: AppIconCache.shared.icon(forPath: item.normalizedPath))
                .resizable()
                .frame(width: 26, height: 26)
                .opacity(item.enabled ? 1 : 0.4)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(item.enabled ? HoldOnTheme.inkPrimary : HoldOnTheme.inkMuted)
                        .lineLimit(1)

                    if item.normalizedPath.contains("/Applications/Setapp/") {
                        HoldOnBadge(text: "Setapp", fg: HoldOnTheme.stateLatestFg, bg: HoldOnTheme.stateLatestBg)
                    }
                    if !item.enabled {
                        HoldOnBadge(text: "已暂停", fg: HoldOnTheme.inkSecondary, bg: HoldOnTheme.bgTrack)
                    }
                    if !FileManager.default.fileExists(atPath: item.normalizedPath) {
                        HoldOnBadge(text: "文件缺失", fg: HoldOnTheme.stateRedFg, bg: HoldOnTheme.stateRedBg)
                    }
                }
                Text(item.normalizedPath)
                    .font(.system(size: 11))
                    .foregroundStyle(HoldOnTheme.inkMuted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 4) {
                Button("移回") {
                    viewModel.restoreToLoginItem(item)
                }
                .buttonStyle(HoldOnGhostButtonStyle())
                .help("移回 macOS 系统登录项")

                Menu {
                    Button {
                        viewModel.moveItem(item, direction: -1)
                    } label: {
                        Label("上移一位", systemImage: "arrow.up")
                    }
                    .disabled(index == 0)

                    Button {
                        viewModel.moveItem(item, direction: 1)
                    } label: {
                        Label("下移一位", systemImage: "arrow.down")
                    }
                    .disabled(index == total - 1)

                    Divider()

                    Button {
                        viewModel.revealAppInFinder(item)
                    } label: {
                        Label("在 Finder 中显示", systemImage: "folder")
                    }

                    Divider()

                    Button(role: .destructive) {
                        viewModel.removeDelayedItem(item)
                    } label: {
                        Label("从延迟列表移除", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(HoldOnTheme.inkSecondary)
                        .frame(width: 24, height: 24)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isHovered ? HoldOnTheme.bgTrack : Color.clear)
                        )
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("更多操作")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(isHovered ? HoldOnTheme.bgRowHover : HoldOnTheme.bgPage)
        .onHover { hovering in
            viewModel.hoveredDelayedID = hovering ? item.id : (viewModel.hoveredDelayedID == item.id ? nil : viewModel.hoveredDelayedID)
        }
    }

    // MARK: - Right Card: macOS Login Items
    private var systemLoginItemsCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("系统登录项")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(HoldOnTheme.inkPrimary)

                Text("\(viewModel.loginItems.count)")
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(HoldOnTheme.inkSecondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(
                        Capsule(style: .continuous)
                            .fill(HoldOnTheme.bgTrack)
                    )

                Spacer()

                if viewModel.isLoadingLoginItems && !viewModel.loginItems.isEmpty {
                    ProgressView()
                        .controlSize(.mini)
                }

                Button {
                    viewModel.refreshLoginItems()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(HoldOnGhostButtonStyle())
                .disabled(viewModel.isLoadingLoginItems)
                .help("刷新系统登录项")
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(HoldOnTheme.bgHeader)

            Rectangle()
                .fill(HoldOnTheme.borderSubtle)
                .frame(height: 1)

            if let err = viewModel.loginItemsError {
                VStack(spacing: 10) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(HoldOnTheme.stateWarnFg)
                    Text(err)
                        .font(.system(size: 12))
                        .foregroundStyle(HoldOnTheme.inkSecondary)
                        .multilineTextAlignment(.center)
                    Button("打开隐私与安全性设置") {
                        viewModel.openAutomationPrivacySettings()
                    }
                    .buttonStyle(HoldOnSecondaryButtonStyle(compact: true))
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.isLoadingLoginItems && viewModel.loginItems.isEmpty {
                ProgressView("读取系统登录项...")
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.loginItems.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(HoldOnTheme.inkIdle)
                    Text("暂无系统登录项")
                        .font(.system(size: 12))
                        .foregroundStyle(HoldOnTheme.inkSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(viewModel.loginItems.enumerated()), id: \.element.id) { index, item in
                            loginItemRow(item: item)
                            if index < viewModel.loginItems.count - 1 {
                                Rectangle()
                                    .fill(HoldOnTheme.borderSubtle)
                                    .frame(height: 1)
                                    .padding(.leading, 14)
                            }
                        }
                    }
                }
            }
        }
        .background(HoldOnTheme.bgPage)
        .clipShape(RoundedRectangle(cornerRadius: HoldOnTheme.radiusCard, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: HoldOnTheme.radiusCard, style: .continuous)
                .stroke(HoldOnTheme.borderCard, lineWidth: 1)
        )
    }

    private func loginItemRow(item: SystemLoginItem) -> some View {
        let isHovered = viewModel.hoveredLoginID == item.id
        let isBusy = viewModel.busyLoginItemIDs.contains(item.id)
        let isDuplicate = viewModel.isAlreadyInDelayedList(item)
        return HStack(spacing: 9) {
            Image(nsImage: AppIconCache.shared.icon(forPath: item.normalizedPath))
                .resizable()
                .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(HoldOnTheme.inkPrimary)
                    .lineLimit(1)
                if item.isSetappApp || isDuplicate {
                    HStack(spacing: 4) {
                        if isDuplicate {
                            HoldOnBadge(text: "重复·已在延迟列表", fg: HoldOnTheme.stateWarnFg, bg: HoldOnTheme.stateWarnBg)
                        }
                        if item.isSetappApp {
                            HoldOnBadge(text: "Setapp", fg: HoldOnTheme.stateLatestFg, bg: HoldOnTheme.stateLatestBg)
                        }
                    }
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

            if isDuplicate {
                Button(isBusy ? "处理中…" : "从系统移除") {
                    viewModel.removeDuplicateFromLoginItems(item)
                }
                .buttonStyle(HoldOnSecondaryButtonStyle(compact: true))
                .disabled(isBusy)
                .help("该应用已在延迟启动列表中，点击仅从 macOS 系统登录项移除以避免重复启动")
            } else {
                Button(isBusy ? "处理中…" : "移入延迟") {
                    viewModel.migrateFromLoginItem(item)
                }
                .buttonStyle(HoldOnSecondaryButtonStyle(compact: true))
                .disabled(isBusy)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8.5)
        .background(isHovered ? HoldOnTheme.bgRowHover : HoldOnTheme.bgPage)
        .onHover { hovering in
            viewModel.hoveredLoginID = hovering ? item.id : (viewModel.hoveredLoginID == item.id ? nil : viewModel.hoveredLoginID)
        }
    }

    // MARK: - Embedded Logs Workspace
    private var logsWorkspace: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("运行日志")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(HoldOnTheme.inkPrimary)
                    Text("自动保留最近 250 行")
                        .font(.system(size: 11.5))
                        .foregroundStyle(HoldOnTheme.inkMuted)
                    Spacer()
                    Button("在 Finder 中显示") {
                        viewModel.revealLogInFinder()
                    }
                    .buttonStyle(HoldOnSecondaryButtonStyle(compact: true))
                    Button("刷新") {
                        viewModel.reloadLog()
                    }
                    .buttonStyle(HoldOnSecondaryButtonStyle(compact: true))
                    Button("清空") {
                        viewModel.clearLog()
                    }
                    .buttonStyle(HoldOnGhostButtonStyle())
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(HoldOnTheme.bgHeader)

                Rectangle()
                    .fill(HoldOnTheme.borderSubtle)
                    .frame(height: 1)

                ScrollView {
                    Text(viewModel.logText.isEmpty ? "暂无运行日志。开机重启或点击下方「立即测试」后将在此显示。" : viewModel.logText)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(viewModel.logText.isEmpty ? HoldOnTheme.inkSecondary : HoldOnTheme.inkPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(16)
                }
            }
            .background(HoldOnTheme.bgPage)
            .clipShape(RoundedRectangle(cornerRadius: HoldOnTheme.radiusCard, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: HoldOnTheme.radiusCard, style: .continuous)
                    .stroke(HoldOnTheme.borderCard, lineWidth: 1)
            )
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    // MARK: - Minimalist Footer Bar
    private var footerBar: some View {
        HStack(spacing: 10) {
            Text("~/Library/Application Support/HoldOn")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(HoldOnTheme.inkMuted)

            Spacer()

            Button("全部还原") {
                viewModel.showRestoreConfirm = true
            }
            .buttonStyle(HoldOnGhostButtonStyle())
            .disabled(viewModel.config.items.isEmpty && !viewModel.isAgentInstalled)

            Button {
                viewModel.runTestNow()
            } label: {
                if viewModel.isRunningTest {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        Text("测试中…")
                    }
                } else {
                    Text("立即测试")
                }
            }
            .buttonStyle(HoldOnSecondaryButtonStyle())
            .disabled(viewModel.isRunningTest || viewModel.config.items.isEmpty)
        }
        .padding(.horizontal, 20)
        .frame(height: 44)
        .background(HoldOnTheme.bgHeader)
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var matched = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                matched = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    guard let data = item as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    Task { @MainActor in
                        viewModel.addAppURLs([url])
                    }
                }
            }
        }
        return matched
    }
}

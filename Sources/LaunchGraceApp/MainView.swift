import AppKit
import LaunchGraceCore
import SwiftUI
import UniformTypeIdentifiers

struct MainView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            Divider()
            bannerSection
            mainSplitContent
            Divider()
            footerBar
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(isPresented: $viewModel.showLogSheet) {
            logSheetView
        }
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
            Text("这会把延迟列表中的所有应用加回 macOS「系统登录项」，并移除 LaunchGrace 的开机启动配置。")
        }
    }

    // MARK: - Top Control Header
    private var headerSection: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.tint)
                    .frame(width: 40, height: 40)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 2) {
                    Text("LaunchGrace")
                        .font(.title3.weight(.semibold))
                    Text("开机延迟错峰启动 · 避免系统权限弹窗 · 平时 0 内存常驻")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 8) {
                    Circle()
                        .fill(viewModel.isAgentInstalled ? Color.green : Color.secondary.opacity(0.4))
                        .frame(width: 8, height: 8)
                    Text(viewModel.isAgentInstalled ? "开机服务已启用" : "开机服务未启用")
                        .font(.subheadline.weight(.medium))
                    Toggle("", isOn: Binding(
                        get: { viewModel.isAgentInstalled },
                        set: { viewModel.setAgentEnabled($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            }

            HStack(spacing: 20) {
                HStack(spacing: 6) {
                    Text("开机后等待")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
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
                            .monospacedDigit()
                            .frame(minWidth: 42, alignment: .trailing)
                    }
                }

                Divider().frame(height: 16)

                HStack(spacing: 6) {
                    Text("应用间隔")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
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
                            .monospacedDigit()
                            .frame(minWidth: 44, alignment: .trailing)
                    }
                }

                Divider().frame(height: 16)

                Toggle("后台静默打开（不抢焦点）", isOn: Binding(
                    get: { viewModel.config.launchInBackground },
                    set: {
                        viewModel.config.launchInBackground = $0
                        viewModel.persistConfig()
                    }
                ))
                .font(.subheadline)

                Spacer()
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    // MARK: - Status / Error Banner
    @ViewBuilder
    private var bannerSection: some View {
        if let err = viewModel.errorBanner {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text(err)
                    .font(.caption)
                    .lineLimit(2)
                Spacer()
                Button("关闭") { viewModel.errorBanner = nil }
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.orange.opacity(0.12))
        } else if let msg = viewModel.statusBanner {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Button("关闭") { viewModel.statusBanner = nil }
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Color.green.opacity(0.08))
        }
    }

    // MARK: - Main Dual Pane
    private var mainSplitContent: some View {
        HStack(spacing: 0) {
            delayedListPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            systemLoginItemsPane
                .frame(width: 340)
                .frame(maxHeight: .infinity)
        }
    }

    private var delayedListPane: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("延迟启动列表（\(viewModel.config.items.count)）")
                        .font(.headline)
                    if !viewModel.config.items.isEmpty {
                        Text("按从上到下顺序依次启动，可拖拽调整顺序")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                Button {
                    viewModel.addAppsViaOpenPanel()
                } label: {
                    Label("添加应用", systemImage: "plus")
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider()

            if viewModel.config.items.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "tray.and.arrow.down")
                        .font(.system(size: 32))
                        .foregroundStyle(.tertiary)
                    Text("还没有添加延迟启动的应用")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text("可以从右侧「系统登录项」一键移入，或直接把 .app 拖到这里")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
            } else {
                List {
                    ForEach(Array(viewModel.config.items.enumerated()), id: \.element.id) { index, item in
                        delayedItemRow(item: item, index: index, total: viewModel.config.items.count)
                    }
                    .onMove { source, destination in
                        viewModel.moveItems(fromOffsets: source, toOffset: destination)
                    }
                }
                .listStyle(.inset)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [6]))
                .padding(6)
                .opacity(viewModel.isDropTargeted ? 1 : 0)
        )
        .onDrop(of: [.fileURL], isTargeted: $viewModel.isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
    }

    private func delayedItemRow(item: DelayedAppItem, index: Int, total: Int) -> some View {
        HStack(spacing: 10) {
            Toggle("", isOn: Binding(
                get: { item.enabled },
                set: { _ in viewModel.toggleItemEnabled(item) }
            ))
            .labelsHidden()
            .toggleStyle(.checkbox)

            Image(nsImage: AppIconCache.shared.icon(forPath: item.normalizedPath))
                .resizable()
                .frame(width: 28, height: 28)
                .opacity(item.enabled ? 1 : 0.45)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(item.enabled ? .primary : .secondary)
                    if item.normalizedPath.contains("/Applications/Setapp/") {
                        Text("Setapp")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.14), in: Capsule())
                            .foregroundStyle(.tint)
                    }
                    if !FileManager.default.fileExists(atPath: item.normalizedPath) {
                        Text("文件缺失")
                            .font(.caption2)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.red.opacity(0.15), in: Capsule())
                            .foregroundStyle(.red)
                    }
                }
                Text(item.normalizedPath)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            HStack(spacing: 8) {
                Button("移回") {
                    viewModel.restoreToLoginItem(item)
                }
                .controlSize(.small)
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
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("更多操作")
            }
        }
        .padding(.vertical, 3)
    }

    private var systemLoginItemsPane: some View {
        VStack(spacing: 0) {
            HStack {
                Text("系统登录项（\(viewModel.availableLoginItems.count)）")
                    .font(.headline)
                Spacer()
                if viewModel.isLoadingLoginItems && !viewModel.loginItems.isEmpty {
                    ProgressView()
                        .controlSize(.mini)
                        .padding(.trailing, 4)
                }
                Button {
                    viewModel.refreshLoginItems()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .disabled(viewModel.isLoadingLoginItems)
                .help("刷新系统登录项")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            if let err = viewModel.loginItemsError {
                VStack(spacing: 10) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 28))
                        .foregroundStyle(.orange)
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("打开隐私与安全性设置") {
                        viewModel.openAutomationPrivacySettings()
                    }
                    .controlSize(.small)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.isLoadingLoginItems && viewModel.loginItems.isEmpty {
                ProgressView("读取系统登录项...")
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.availableLoginItems.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.seal")
                        .font(.system(size: 28))
                        .foregroundStyle(.tertiary)
                    Text("没有更多可移入的系统登录项")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(viewModel.availableLoginItems) { item in
                    HStack(spacing: 8) {
                        Image(nsImage: AppIconCache.shared.icon(forPath: item.normalizedPath))
                            .resizable()
                            .frame(width: 24, height: 24)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.name)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            if item.isSetappApp {
                                Text("Setapp")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button(viewModel.busyLoginItemIDs.contains(item.id) ? "处理中..." : "移入延迟") {
                            viewModel.migrateFromLoginItem(item)
                        }
                        .controlSize(.small)
                        .disabled(viewModel.busyLoginItemIDs.contains(item.id))
                    }
                    .padding(.vertical, 2)
                }
                .listStyle(.inset)
            }
        }
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))
    }

    // MARK: - Footer
    private var footerBar: some View {
        HStack(spacing: 10) {
            Text("配置存储于 ~/Library/Application Support/LaunchGrace")
                .font(.caption2)
                .foregroundStyle(.tertiary)

            Spacer()

            Button("查看日志") {
                viewModel.reloadLog()
                viewModel.showLogSheet = true
            }
            .controlSize(.small)

            Button {
                viewModel.runTestNow()
            } label: {
                if viewModel.isRunningTest {
                    ProgressView().controlSize(.mini)
                } else {
                    Text("立即测试")
                }
            }
            .controlSize(.small)
            .disabled(viewModel.isRunningTest || viewModel.config.items.isEmpty)

            Button("全部还原") {
                viewModel.showRestoreConfirm = true
            }
            .controlSize(.small)
            .disabled(viewModel.config.items.isEmpty && !viewModel.isAgentInstalled)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Log Sheet
    private var logSheetView: some View {
        VStack(spacing: 0) {
            HStack {
                Text("运行日志")
                    .font(.headline)
                Spacer()
                Button("在 Finder 中显示") {
                    viewModel.revealLogInFinder()
                }
                .controlSize(.small)
                Button("清空") {
                    viewModel.clearLog()
                }
                .controlSize(.small)
                Button("完成") {
                    viewModel.showLogSheet = false
                }
                .keyboardShortcut(.defaultAction)
                .controlSize(.small)
            }
            .padding()

            Divider()

            ScrollView {
                Text(viewModel.logText.isEmpty ? "暂无运行日志。开机重启或点击「立即测试」后将在此显示。" : viewModel.logText)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding()
            }
        }
        .frame(width: 620, height: 380)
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

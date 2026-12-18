import AppKit
import Foundation
import HoldOnCore
import UniformTypeIdentifiers

enum HoldOnTab: String, CaseIterable {
    case queue = "启动管理"
    case logs = "运行日志"
}

@MainActor
final class AppViewModel: ObservableObject {
    @Published var activeTab: HoldOnTab = .queue
    @Published var config: AppConfig
    @Published var loginItems: [SystemLoginItem] = []
    @Published var loginItemsError: String?
    @Published var isLoadingLoginItems = false
    @Published var busyLoginItemIDs: Set<String> = []
    @Published var isAgentInstalled = false
    @Published var isRunningTest = false
    @Published var statusBanner: String?
    @Published var errorBanner: String?
    @Published var logText: String = ""
    @Published var showRestoreConfirm = false
    @Published var isDropTargeted = false
    @Published var hoveredDelayedID: UUID?
    @Published var hoveredLoginID: String?

    private let store: ConfigStore
    private let agentManager: LaunchAgentManager
    private let loginBridge: LoginItemsBridge

    init(
        store: ConfigStore = ConfigStore(),
        agentManager: LaunchAgentManager = LaunchAgentManager(),
        loginBridge: LoginItemsBridge = LoginItemsBridge()
    ) {
        self.store = store
        self.agentManager = agentManager
        self.loginBridge = loginBridge
        self.config = store.load()
        self.isAgentInstalled = agentManager.isInstalled
        self.logText = store.readLog()

        syncAgentExecutableIfMoved()
        refreshLoginItems()
    }

    /// 如果用户把 HoldOn.app 移动到了新位置（如拖进 /Applications），自动修正 LaunchAgent 路径
    private func syncAgentExecutableIfMoved() {
        guard agentManager.isInstalled else { return }
        let currentExec = Self.currentExecutablePath()
        if agentManager.installedExecutablePath() != currentExec {
            try? agentManager.install(executablePath: currentExec)
        }
    }

    static func currentExecutablePath() -> String {
        Bundle.main.executableURL?.standardizedFileURL.path
            ?? URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL.path
    }

    func persistConfig() {
        do {
            try store.save(config)
            errorBanner = nil
        } catch {
            errorBanner = "保存配置失败：\(error.localizedDescription)"
        }
    }

    func setAgentEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try agentManager.install(executablePath: Self.currentExecutablePath())
                isAgentInstalled = true
                statusBanner = "已启用开机延迟服务（下次登录自动生效，平时不常驻内存）"
            } else {
                try agentManager.uninstall()
                isAgentInstalled = false
                statusBanner = "已停用开机延迟服务"
            }
            errorBanner = nil
        } catch {
            errorBanner = "更新开机服务失败：\(error.localizedDescription)"
            isAgentInstalled = agentManager.isInstalled
        }
    }

    func refreshLoginItems() {
        isLoadingLoginItems = true
        loginItemsError = nil
        let bridge = self.loginBridge
        Task.detached(priority: .userInitiated) {
            do {
                let items = try bridge.fetchLoginItems()
                await MainActor.run {
                    self.loginItems = items
                    self.isLoadingLoginItems = false
                }
            } catch {
                await MainActor.run {
                    self.loginItemsError = error.localizedDescription
                    self.isLoadingLoginItems = false
                }
            }
        }
    }

    /// 判断某个系统登录项是否已经存在于延迟启动列表中
    func isAlreadyInDelayedList(_ item: SystemLoginItem) -> Bool {
        let p = item.normalizedPath
        guard !p.isEmpty else { return false }
        return config.items.contains { $0.normalizedPath == p }
    }

    /// 仅从 macOS 系统登录项移除重复项（保留左侧延迟启动列表中的条目）
    func removeDuplicateFromLoginItems(_ item: SystemLoginItem) {
        guard !busyLoginItemIDs.contains(item.id) else { return }
        busyLoginItemIDs.insert(item.id)
        let bridge = self.loginBridge
        Task.detached(priority: .userInitiated) {
            do {
                try bridge.removeLoginItem(name: item.name, path: item.path)
                await MainActor.run {
                    self.busyLoginItemIDs.remove(item.id)
                    self.loginItems.removeAll { $0.id == item.id }
                    self.statusBanner = "已从系统登录项移除重复项「\(item.name)」"
                }
            } catch {
                await MainActor.run {
                    self.busyLoginItemIDs.remove(item.id)
                    self.errorBanner = "移除失败：\(error.localizedDescription)"
                }
            }
        }
    }

    /// 一键从系统登录项移入延迟启动
    func migrateFromLoginItem(_ item: SystemLoginItem) {
        guard !item.path.isEmpty else {
            errorBanner = "无法移入「\(item.name)」：未读取到有效路径"
            return
        }
        guard !busyLoginItemIDs.contains(item.id) else { return }
        busyLoginItemIDs.insert(item.id)
        let bridge = self.loginBridge
        Task.detached(priority: .userInitiated) {
            do {
                try bridge.removeLoginItem(name: item.name, path: item.path)
                await MainActor.run {
                    self.busyLoginItemIDs.remove(item.id)
                    self.loginItems.removeAll { $0.id == item.id }
                    let newItem = ConfigStore.makeItem(fromAppPath: item.path, migratedFromLoginItems: true)
                    ConfigStore.addItem(newItem, to: &self.config)
                    self.persistConfig()
                    if !self.isAgentInstalled {
                        self.setAgentEnabled(true)
                    }
                    self.statusBanner = "已将「\(item.name)」从系统登录项移入延迟启动"
                }
            } catch {
                await MainActor.run {
                    self.busyLoginItemIDs.remove(item.id)
                    self.errorBanner = "移入失败：\(error.localizedDescription)"
                }
            }
        }
    }

    /// 一键移回系统登录项
    func restoreToLoginItem(_ item: DelayedAppItem) {
        let bridge = self.loginBridge
        Task.detached(priority: .userInitiated) {
            do {
                try bridge.addLoginItem(path: item.normalizedPath, hidden: false)
                await MainActor.run {
                    self.config.items.removeAll { $0.id == item.id }
                    self.persistConfig()
                    let restoredItem = SystemLoginItem(name: item.name, path: item.normalizedPath, hidden: false)
                    if !self.loginItems.contains(where: { $0.normalizedPath == restoredItem.normalizedPath }) {
                        self.loginItems.append(restoredItem)
                    }
                    self.statusBanner = "已将「\(item.name)」还原回系统登录项"
                }
            } catch {
                await MainActor.run {
                    self.errorBanner = "移回系统登录项失败：\(error.localizedDescription)"
                }
            }
        }
    }

    func removeDelayedItem(_ item: DelayedAppItem) {
        config.items.removeAll { $0.id == item.id }
        persistConfig()
        statusBanner = "已从延迟启动列表移除「\(item.name)」"
    }

    func toggleItemEnabled(_ item: DelayedAppItem) {
        guard let idx = config.items.firstIndex(where: { $0.id == item.id }) else { return }
        config.items[idx].enabled.toggle()
        persistConfig()
    }

    func moveItem(_ item: DelayedAppItem, direction: Int) {
        ConfigStore.moveItem(id: item.id, direction: direction, in: &config)
        persistConfig()
    }

    func moveItems(fromOffsets source: IndexSet, toOffset destination: Int) {
        config.items.move(fromOffsets: source, toOffset: destination)
        persistConfig()
    }

    func revealAppInFinder(_ item: DelayedAppItem) {
        let url = URL(fileURLWithPath: item.normalizedPath)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// 打开原生文件选择器添加 .app
    func addAppsViaOpenPanel() {
        let panel = NSOpenPanel()
        panel.title = "选择要延迟启动的应用"
        panel.prompt = "添加"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)

        if panel.runModal() == .OK {
            addAppURLs(panel.urls)
        }
    }

    func addAppURLs(_ urls: [URL]) {
        var added = 0
        for url in urls where url.pathExtension.lowercased() == "app" {
            let item = ConfigStore.makeItem(fromAppPath: url.path, migratedFromLoginItems: false)
            if ConfigStore.addItem(item, to: &config) {
                added += 1
            }
        }
        if added > 0 {
            persistConfig()
            if !isAgentInstalled {
                setAgentEnabled(true)
            }
            statusBanner = "已添加 \(added) 个应用到延迟启动列表"
        } else {
            statusBanner = "所选应用已在列表中（或不是 .app 文件）"
        }
    }

    func runTestNow() {
        guard !isRunningTest else { return }
        isRunningTest = true
        statusBanner = "正在测试运行（跳过初始等待，已运行的应用将自动跳过）..."
        let storeRef = self.store
        Task.detached(priority: .userInitiated) {
            let runner = DelayedRunner(store: storeRef)
            let summary = runner.run(skipInitialDelay: true)
            let updatedLog = storeRef.readLog()
            await MainActor.run {
                self.isRunningTest = false
                self.logText = updatedLog
                self.statusBanner = "测试完成：启动 \(summary.launchedCount) 个，跳过已运行 \(summary.skippedRunningCount) 个，缺失 \(summary.missingCount) 个"
            }
        }
    }

    /// 全部还原：把所有延迟列表里的应用加回系统登录项并卸载 LaunchAgent
    func restoreAllAndUninstall() {
        let itemsToRestore = config.items
        let bridge = self.loginBridge
        Task.detached(priority: .userInitiated) {
            var restored = 0
            for item in itemsToRestore {
                if FileManager.default.fileExists(atPath: item.normalizedPath) {
                    if (try? bridge.addLoginItem(path: item.normalizedPath, hidden: false)) != nil {
                        restored += 1
                    }
                }
            }
            let restoredCount = restored
            await MainActor.run {
                self.config.items.removeAll()
                self.persistConfig()
                self.setAgentEnabled(false)
                self.statusBanner = "已将 \(restoredCount) 个应用全部还原回系统登录项，并停用开机延迟服务"
                self.refreshLoginItems()
            }
        }
    }

    func reloadLog() {
        logText = store.readLog()
    }

    func clearLog() {
        store.clearLog()
        logText = ""
    }

    func revealLogInFinder() {
        if !FileManager.default.fileExists(atPath: store.logURL.path) {
            store.appendLog(["[HoldOn] 日志文件已创建"])
        }
        NSWorkspace.shared.activateFileViewerSelecting([store.logURL])
    }

    func openAutomationPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }
}

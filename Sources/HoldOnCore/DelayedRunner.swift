import AppKit
import Foundation

/// 延迟错峰启动执行引擎（支持开机 --run-delayed 与界面手动测试）
public struct DelayedRunner: Sendable {
    private let store: ConfigStore

    public init(store: ConfigStore = ConfigStore()) {
        self.store = store
    }

    /// 同步执行一次延迟启动流程（CLI 与后台 Task 均可安全调用）
    @discardableResult
    public func run(skipInitialDelay: Bool = false, onProgress: (@Sendable (String) -> Void)? = nil) -> RunSummary {
        let config = store.load()
        var summary = RunSummary()
        var logs: [String] = []

        func record(_ msg: String) {
            let line = "[\(Self.timestamp())] \(msg)"
            logs.append(line)
            summary.messages.append(line)
            onProgress?(msg)
        }

        let enabledItems = config.items.filter(\.enabled)
        guard !enabledItems.isEmpty else {
            record("延迟启动列表为空或均已禁用，本次跳过。")
            store.appendLog(logs)
            return summary
        }

        let modeLabel = skipInitialDelay ? "手动测试" : "开机延迟启动"
        record("开始\(modeLabel)：共 \(enabledItems.count) 个应用，初始等待 \(skipInitialDelay ? 0 : config.initialDelaySeconds)s，间隔 \(config.intervalSeconds)s")

        if !skipInitialDelay, config.initialDelaySeconds > 0 {
            Thread.sleep(forTimeInterval: config.initialDelaySeconds)
        }

        for (index, item) in enabledItems.enumerated() {
            let path = item.normalizedPath
            if !FileManager.default.fileExists(atPath: path) {
                summary.missingCount += 1
                record("跳过(文件不存在): \(item.name) (\(path))")
                continue
            }

            if config.skipIfAlreadyRunning && Self.isAppRunning(item) {
                summary.skippedRunningCount += 1
                record("跳过(已在运行): \(item.name)")
                continue
            }

            if let extra = item.extraDelaySeconds, extra > 0 {
                Thread.sleep(forTimeInterval: extra)
            }

            let ok = Self.openApp(atPath: path, inBackground: config.launchInBackground)
            if ok {
                summary.launchedCount += 1
                record("已启动: \(item.name)")
            } else {
                summary.failedCount += 1
                record("启动失败: \(item.name) (\(path))")
            }

            if index < enabledItems.count - 1, config.intervalSeconds > 0 {
                Thread.sleep(forTimeInterval: config.intervalSeconds)
            }
        }

        record("本次完成：启动 \(summary.launchedCount) 个，跳过已运行 \(summary.skippedRunningCount) 个，缺失 \(summary.missingCount) 个，失败 \(summary.failedCount) 个。")
        store.appendLog(logs)
        return summary
    }

    public static func isAppRunning(_ item: DelayedAppItem) -> Bool {
        let running = NSWorkspace.shared.runningApplications
        let targetPath = item.normalizedPath
        for app in running {
            if let bid = item.bundleIdentifier, !bid.isEmpty, app.bundleIdentifier == bid {
                return true
            }
            if let url = app.bundleURL?.standardizedFileURL.path, url == targetPath {
                return true
            }
        }
        return false
    }

    public static func openApp(atPath path: String, inBackground: Bool) -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        var args: [String] = []
        if inBackground {
            args.append("-g")
        }
        args.append(path)
        proc.arguments = args
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
            return proc.terminationStatus == 0
        } catch {
            return false
        }
    }

    private static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: Date())
    }
}

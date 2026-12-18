import Foundation

/// 管理配置文件与日志文件的读写（全部位于当前用户标准目录，无硬编码路径）
public final class ConfigStore: Sendable {
    public let configURL: URL
    public let logURL: URL

    public static let defaultConfigURL: URL = {
        let base = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/LaunchGrace", isDirectory: true)
        return base.appendingPathComponent("config.json")
    }()

    public static let defaultLogURL: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/LaunchGrace.log")
    }()

    public init(configURL: URL = ConfigStore.defaultConfigURL, logURL: URL = ConfigStore.defaultLogURL) {
        self.configURL = configURL
        self.logURL = logURL
    }

    public func load() -> AppConfig {
        guard FileManager.default.fileExists(atPath: configURL.path),
              let data = try? Data(contentsOf: configURL) else {
            return AppConfig()
        }
        let decoder = JSONDecoder()
        return (try? decoder.decode(AppConfig.self, from: data)) ?? AppConfig()
    }

    public func save(_ config: AppConfig) throws {
        let dir = configURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(config)
        try data.write(to: configURL, options: .atomic)
    }

    /// 构造一个应用条目（自动解析显示名和 Bundle ID）
    public static func makeItem(fromAppPath path: String, migratedFromLoginItems: Bool = false) -> DelayedAppItem {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL
        let bundle = Bundle(url: standardized)
        let displayName = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? standardized.deletingPathExtension().lastPathComponent
        let bundleId = bundle?.bundleIdentifier
        return DelayedAppItem(
            name: displayName,
            appPath: standardized.path,
            bundleIdentifier: bundleId,
            enabled: true,
            migratedFromLoginItems: migratedFromLoginItems
        )
    }

    /// 往配置中添加应用（按规范化路径去重）
    @discardableResult
    public static func addItem(_ item: DelayedAppItem, to config: inout AppConfig) -> Bool {
        let target = item.normalizedPath
        if config.items.contains(where: { $0.normalizedPath == target }) {
            return false
        }
        config.items.append(item)
        return true
    }

    /// 移动排序
    public static func moveItem(id: UUID, direction: Int, in config: inout AppConfig) {
        guard let idx = config.items.firstIndex(where: { $0.id == id }) else { return }
        let dest = idx + direction
        guard dest >= 0, dest < config.items.count else { return }
        config.items.swapAt(idx, dest)
    }

    /// 写入日志并自动截断保留最近 maxLines 行，防止长期膨胀
    public func appendLog(_ lines: [String], maxLines: Int = 250) {
        guard !lines.isEmpty else { return }
        let dir = logURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        var existing: [String] = []
        if let raw = try? String(contentsOf: logURL, encoding: .utf8) {
            existing = raw.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            if existing.last == "" { existing.removeLast() }
        }
        existing.append(contentsOf: lines)
        if existing.count > maxLines {
            existing = Array(existing.suffix(maxLines))
        }
        let content = existing.joined(separator: "\n") + "\n"
        try? content.write(to: logURL, atomically: true, encoding: .utf8)
    }

    public func readLog() -> String {
        (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
    }

    public func clearLog() {
        try? "".write(to: logURL, atomically: true, encoding: .utf8)
    }
}

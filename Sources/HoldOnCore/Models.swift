import Foundation

/// 单个延迟启动的应用条目
public struct DelayedAppItem: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var appPath: String
    public var bundleIdentifier: String?
    public var enabled: Bool
    /// 可选：单独覆盖全局间隔，nil 表示使用全局间隔
    public var extraDelaySeconds: Double?
    /// 标记是否原本从系统登录项迁入，便于一键还原
    public var migratedFromLoginItems: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        appPath: String,
        bundleIdentifier: String? = nil,
        enabled: Bool = true,
        extraDelaySeconds: Double? = nil,
        migratedFromLoginItems: Bool = false
    ) {
        self.id = id
        self.name = name
        self.appPath = appPath
        self.bundleIdentifier = bundleIdentifier
        self.enabled = enabled
        self.extraDelaySeconds = extraDelaySeconds
        self.migratedFromLoginItems = migratedFromLoginItems
    }

    /// 规范化路径（去尾斜杠）用于去重比较
    public var normalizedPath: String {
        URL(fileURLWithPath: appPath).standardizedFileURL.path
    }
}

/// 全局延迟启动配置
public struct AppConfig: Codable, Equatable, Sendable {
    public var initialDelaySeconds: Double
    public var intervalSeconds: Double
    public var launchInBackground: Bool
    public var skipIfAlreadyRunning: Bool
    public var items: [DelayedAppItem]

    public init(
        initialDelaySeconds: Double = 12.0,
        intervalSeconds: Double = 0.8,
        launchInBackground: Bool = true,
        skipIfAlreadyRunning: Bool = true,
        items: [DelayedAppItem] = []
    ) {
        self.initialDelaySeconds = initialDelaySeconds
        self.intervalSeconds = intervalSeconds
        self.launchInBackground = launchInBackground
        self.skipIfAlreadyRunning = skipIfAlreadyRunning
        self.items = items
    }
}

/// 系统登录项条目（从 macOS System Events 读取）
public struct SystemLoginItem: Identifiable, Equatable, Sendable {
    public var id: String { normalizedPath.isEmpty ? name : normalizedPath }
    public var name: String
    public var path: String
    public var hidden: Bool

    public init(name: String, path: String, hidden: Bool = false) {
        self.name = name
        self.path = path
        self.hidden = hidden
    }

    public var normalizedPath: String {
        guard !path.isEmpty else { return "" }
        return URL(fileURLWithPath: path).standardizedFileURL.path
    }

    public var isSetappApp: Bool {
        path.contains("/Applications/Setapp/")
    }
}

/// 延迟执行结果摘要
public struct RunSummary: Equatable, Sendable {
    public var launchedCount: Int
    public var skippedRunningCount: Int
    public var missingCount: Int
    public var failedCount: Int
    public var messages: [String]

    public init(
        launchedCount: Int = 0,
        skippedRunningCount: Int = 0,
        missingCount: Int = 0,
        failedCount: Int = 0,
        messages: [String] = []
    ) {
        self.launchedCount = launchedCount
        self.skippedRunningCount = skippedRunningCount
        self.missingCount = missingCount
        self.failedCount = failedCount
        self.messages = messages
    }
}

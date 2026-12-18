import Foundation

/// 管理 ~/Library/LaunchAgents/com.launchgrace.runner.plist 的安装、检测与卸载
public struct LaunchAgentManager: Sendable {
    public static let label = "com.launchgrace.runner"

    public let plistURL: URL
    public let logURL: URL

    public static let defaultPlistURL: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }()

    public init(
        plistURL: URL = LaunchAgentManager.defaultPlistURL,
        logURL: URL = ConfigStore.defaultLogURL
    ) {
        self.plistURL = plistURL
        self.logURL = logURL
    }

    public var isInstalled: Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    /// 读取当前 plist 中记录的可执行文件路径
    public func installedExecutablePath() -> String? {
        guard let data = try? Data(contentsOf: plistURL),
              let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let args = dict["ProgramArguments"] as? [String] else {
            return nil
        }
        return args.first
    }

    /// 生成规范 XML Plist 数据
    public func buildPlistData(executablePath: String) throws -> Data {
        let dict: [String: Any] = [
            "Label": Self.label,
            "ProgramArguments": [executablePath, "--run-delayed"],
            "RunAtLoad": true,
            "KeepAlive": false,
            "ProcessType": "Background",
            "StandardOutPath": logURL.path,
            "StandardErrorPath": logURL.path
        ]
        return try PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
    }

    /// 安装（或更新）开机自启 LaunchAgent；仅落盘 plist，不立刻触发启动，下次登录自动生效
    public func install(executablePath: String) throws {
        let dir = plistURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try buildPlistData(executablePath: executablePath)
        try data.write(to: plistURL, options: .atomic)
    }

    /// 卸载开机自启 LaunchAgent
    public func uninstall() throws {
        // 先尝试从当前 GUI 会话卸载（若未加载会返回非 0，忽略即可）
        let uid = getuid()
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        proc.arguments = ["bootout", "gui/\(uid)", plistURL.path]
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        try? proc.run()
        proc.waitUntilExit()

        if FileManager.default.fileExists(atPath: plistURL.path) {
            try FileManager.default.removeItem(at: plistURL)
        }
    }
}

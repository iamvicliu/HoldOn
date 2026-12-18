import Foundation
import LaunchGraceCore

var passed = 0
var failed = 0

func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
    if condition() {
        passed += 1
    } else {
        failed += 1
        fputs("FAIL: \(message)\n", stderr)
    }
}

func makeTempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("LaunchGraceTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

do {
    // 1. 配置持久化读写与路径规范化去重
    do {
        let tempDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ConfigStore(
            configURL: tempDir.appendingPathComponent("config.json"),
            logURL: tempDir.appendingPathComponent("run.log")
        )
        var cfg = AppConfig(initialDelaySeconds: 15, intervalSeconds: 1.2)
        let first = DelayedAppItem(name: "PopClip", appPath: "/Applications/Setapp/PopClip.app/")
        let duplicate = DelayedAppItem(name: "PopClip", appPath: "/Applications/Setapp/PopClip.app")
        let second = DelayedAppItem(name: "Mos", appPath: "/Applications/Mos.app")

        expect(ConfigStore.addItem(first, to: &cfg) == true, "first item added")
        expect(ConfigStore.addItem(duplicate, to: &cfg) == false, "duplicate path rejected")
        expect(ConfigStore.addItem(second, to: &cfg) == true, "second item added")
        expect(cfg.items.count == 2, "items count is 2")

        try store.save(cfg)
        let loaded = store.load()
        expect(loaded == cfg, "config round-trip equals original")
    }

    // 2. 应用列表上下排序与越界保护
    do {
        var cfg = AppConfig()
        let a = DelayedAppItem(name: "A", appPath: "/Applications/A.app")
        let b = DelayedAppItem(name: "B", appPath: "/Applications/B.app")
        let c = DelayedAppItem(name: "C", appPath: "/Applications/C.app")
        cfg.items = [a, b, c]

        ConfigStore.moveItem(id: b.id, direction: -1, in: &cfg)
        expect(cfg.items.map(\.name) == ["B", "A", "C"], "move up swaps items")
        ConfigStore.moveItem(id: b.id, direction: -1, in: &cfg)
        expect(cfg.items.map(\.name) == ["B", "A", "C"], "out-of-bounds move is safe")
    }

    // 3. LaunchAgent XML Plist 生成与安装检测
    do {
        let tempDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let plistURL = tempDir.appendingPathComponent("com.launchgrace.runner.plist")
        let logURL = tempDir.appendingPathComponent("LaunchGrace.log")
        let manager = LaunchAgentManager(plistURL: plistURL, logURL: logURL)

        expect(manager.isInstalled == false, "initially not installed")
        let execPath = "/Applications/LaunchGrace.app/Contents/MacOS/LaunchGrace"
        try manager.install(executablePath: execPath)

        expect(manager.isInstalled == true, "installed after install()")
        expect(manager.installedExecutablePath() == execPath, "installed exec path matches")

        let rawData = try Data(contentsOf: plistURL)
        let parsed = try PropertyListSerialization.propertyList(from: rawData, format: nil) as? [String: Any]
        expect(parsed?["Label"] as? String == LaunchAgentManager.label, "plist label matches")
        expect(parsed?["RunAtLoad"] as? Bool == true, "plist RunAtLoad is true")
        expect(parsed?["ProgramArguments"] as? [String] == [execPath, "--run-delayed"], "plist ProgramArguments matches")
    }

    // 4. 系统登录项 Tab 输出解析与 Setapp 识别
    do {
        let raw = "CleanShot X\t/Applications/Setapp/CleanShot X.app\tfalse\nLoon\t/Applications/Loon.app\ttrue"
        let items = LoginItemsBridge.parseTabSeparatedOutput(raw)
        expect(items.count == 2, "parsed 2 login items")
        expect(items[0].name == "CleanShot X", "first item name")
        expect(items[0].isSetappApp == true, "Setapp path recognized")
        expect(items[0].hidden == false, "first item hidden=false")
        expect(items[1].name == "Loon", "second item name")
        expect(items[1].hidden == true, "second item hidden=true")
    }

    // 5. 日志自动轮转截断
    do {
        let tempDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ConfigStore(
            configURL: tempDir.appendingPathComponent("config.json"),
            logURL: tempDir.appendingPathComponent("LaunchGrace.log")
        )
        let lines = (1...30).map { "line-\($0)" }
        store.appendLog(lines, maxLines: 10)
        let saved = store.readLog().split(separator: "\n").map(String.init)
        expect(saved.count == 10, "log truncated to maxLines")
        expect(saved.first == "line-21", "log keeps newest lines")
        expect(saved.last == "line-30", "log ends with latest line")
    }
} catch {
    fputs("UNEXPECTED ERROR: \(error)\n", stderr)
    exit(1)
}

print("LaunchGraceSelfTest: \(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)

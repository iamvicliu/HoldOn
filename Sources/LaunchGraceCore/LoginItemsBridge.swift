import Foundation

public enum LoginItemsError: LocalizedError, Sendable {
    case scriptFailed(String)

    public var errorDescription: String? {
        switch self {
        case .scriptFailed(let detail):
            return detail
        }
    }
}

/// 通过 AppleScript 安全读写 macOS 系统「登录项」（仅操作经典 Login Items）
public struct LoginItemsBridge: Sendable {
    public init() {}

    public func fetchLoginItems() throws -> [SystemLoginItem] {
        let script = """
        tell application "System Events"
            set rowBuffer to {}
            repeat with itemRef in every login item
                set n to name of itemRef
                set p to path of itemRef
                set h to hidden of itemRef
                set end of rowBuffer to (n & tab & p & tab & (h as text))
            end repeat
            set AppleScript's text item delimiters to linefeed
            return rowBuffer as text
        end tell
        """
        let output = try runAppleScript(script, arguments: [])
        return Self.parseTabSeparatedOutput(output)
    }

    /// 从系统登录项中移除（优先按精确路径过滤删除，其次按名称过滤删除）
    public func removeLoginItem(name: String, path: String) throws {
        let script = """
        on run argv
            set targetName to item 1 of argv
            set targetPath to item 2 of argv
            tell application "System Events"
                set removedAny to false
                if targetPath is not "" then
                    set byPath to (every login item whose path is targetPath)
                    if (count of byPath) > 0 then
                        delete (every login item whose path is targetPath)
                        set removedAny to true
                    end if
                end if
                if (not removedAny) and targetName is not "" then
                    set byName to (every login item whose name is targetName)
                    if (count of byName) > 0 then
                        delete (every login item whose name is targetName)
                    end if
                end if
            end tell
        end run
        """
        _ = try runAppleScript(script, arguments: [name, path])
    }

    /// 添加回系统登录项（自动防重）
    public func addLoginItem(path: String, hidden: Bool = false) throws {
        let script = """
        on run argv
            set targetPath to item 1 of argv
            set shouldHide to (item 2 of argv) is "true"
            tell application "System Events"
                repeat with itemRef in every login item
                    if path of itemRef is targetPath then
                        return "exists"
                    end if
                end repeat
                make login item at end with properties {path:targetPath, hidden:shouldHide}
                return "added"
            end tell
        end run
        """
        _ = try runAppleScript(script, arguments: [path, hidden ? "true" : "false"])
    }

    public static func parseTabSeparatedOutput(_ raw: String) -> [SystemLoginItem] {
        raw.split(whereSeparator: \.isNewline).compactMap { line in
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 2 else { return nil }
            let name = parts[0].trimmingCharacters(in: .whitespaces)
            let path = parts[1].trimmingCharacters(in: .whitespaces)
            let hidden = parts.count >= 3 ? (parts[2].trimmingCharacters(in: .whitespaces).lowercased() == "true") : false
            guard !name.isEmpty || !path.isEmpty else { return nil }
            return SystemLoginItem(name: name, path: path, hidden: hidden)
        }
    }

    private func runAppleScript(_ source: String, arguments: [String]) throws -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        var args = ["-e", source]
        if !arguments.isEmpty {
            args.append("--")
            args.append(contentsOf: arguments)
        }
        proc.arguments = args

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        try proc.run()
        proc.waitUntilExit()

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        let outStr = String(data: outData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let errStr = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if proc.terminationStatus != 0 {
            if errStr.contains("-1743") || errStr.localizedCaseInsensitiveContains("not authorized") {
                throw LoginItemsError.scriptFailed("尚未获得「自动化 → System Events」权限，请在系统设置 → 隐私与安全性 → 自动化中允许 LaunchGrace 控制 System Events。")
            }
            throw LoginItemsError.scriptFailed(errStr.isEmpty ? "osascript 执行失败 (exit \(proc.terminationStatus))" : errStr)
        }
        return outStr
    }
}

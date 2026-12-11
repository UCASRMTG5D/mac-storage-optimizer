import Foundation
import AppKit

/// 删除启动项残留。
///
/// /Library/LaunchDaemons 与 /Library/LaunchAgents 下的文件属于 root:wheel，
/// 普通用户没有写权限，必须借助系统的提权授权面板。这里用 AppleScript
/// 调用 `do shell script ... with administrator privileges`，由用户在系统弹窗中
/// 输入管理员密码；应用本身不保存、也不接触密码。
///
/// 关键设计：一次删除操作中，所有需要提权的步骤会合并成**一条**脚本，
/// 用户只需输入一次密码，而不是每项弹一次框。
enum LaunchItemRemover {

    struct RemovalResult {
        var removed: [String] = []
        var failed: [(path: String, reason: String)] = []

        var summary: String {
            if removed.isEmpty {
                return failed.first.map { "删除失败：\($0.reason)" } ?? "没有可删除的项目"
            }
            if failed.isEmpty {
                return "已删除并卸载 \(removed.count) 项"
            }
            return "已删除 \(removed.count) 项，\(failed.count) 项失败：\(failed[0].reason)"
        }
    }

    /// 从 plist 读取服务 Label。
    private static func label(of item: LaunchItem) -> String? {
        guard let data = try? Data(contentsOf: item.url),
              let plist = try? PropertyListSerialization.propertyList(
                from: data, options: [], format: nil) as? [String: Any] else { return nil }
        return plist["Label"] as? String
    }

    /// 判断文件所在目录是否需要提权。
    private static func needsPrivilege(_ item: LaunchItem) -> Bool {
        let dir = item.url.deletingLastPathComponent().path
        return dir == "/Library/LaunchDaemons" || dir == "/Library/LaunchAgents"
    }

    /// 构造卸载命令。LaunchAgent 可能加载在 system、gui/<uid> 或 user/<uid> 三个域，
    /// 需要逐个尝试，否则会残留一个仍在运行的实例。
    private static func bootoutCommand(label: String, plist: String, dir: String) -> String {
        let uid = getuid()
        let domains = dir == "/Library/LaunchDaemons"
            ? ["system/\(label)", "gui/\(uid)/\(label)", "user/\(uid)/\(label)"]
            : ["gui/\(uid)/\(label)", "user/\(uid)/\(label)", "system/\(label)"]
        var parts = domains.map { "launchctl bootout \($0) 2>/dev/null" }
        parts.append("launchctl unload \(shellQuote(plist)) 2>/dev/null")
        parts.append("true")
        return parts.joined(separator: "; ")
    }

    /// 删除启动项：先从 launchd 卸载，再删除 plist。
    static func remove(_ items: [LaunchItem], alsoRemoveExecutables: Bool) -> RemovalResult {
        var result = RemovalResult()

        var privilegedScripts: [String] = []
        var privilegedItems: [LaunchItem] = []

        for item in items {
            var parts: [String] = []
            if let lbl = label(of: item) {
                parts.append(bootoutCommand(
                    label: lbl,
                    plist: item.url.path,
                    dir: item.url.deletingLastPathComponent().path))
            }
            parts.append("rm -f \(shellQuote(item.url.path))")
            let script = parts.joined(separator: "; ")

            if needsPrivilege(item) {
                privilegedScripts.append(script)
                privilegedItems.append(item)
            } else if let err = run(script, privileged: false) {
                result.failed.append((item.url.lastPathComponent, err))
            }
        }

        // 免密项已处理完，这里判定它们的结果。
        for item in items where !needsPrivilege(item) {
            if FileManager.default.fileExists(atPath: item.url.path) {
                if !result.failed.contains(where: { $0.path == item.url.lastPathComponent }) {
                    result.failed.append((item.url.lastPathComponent, "文件仍存在"))
                }
            } else {
                result.removed.append(item.url.lastPathComponent)
            }
        }

        // 所有提权项合并为一条脚本，只弹一次授权框。
        if !privilegedScripts.isEmpty {
            let combined = privilegedScripts.joined(separator: "; ")
            let error = run(combined, privileged: true)
            for item in privilegedItems {
                if FileManager.default.fileExists(atPath: item.url.path) {
                    result.failed.append(
                        (item.url.lastPathComponent, error ?? "未获得管理员授权"))
                } else {
                    result.removed.append(item.url.lastPathComponent)
                }
            }
        }

        return result
    }

    /// 清理孤儿可执行文件（已卸载应用遗留的二进制）。提权项同样合并为一次授权。
    static func removeOrphanExecutables(_ items: [LaunchItem]) -> RemovalResult {
        var result = RemovalResult()
        var privilegedScripts: [String] = []
        var privilegedPaths: [String] = []
        var plainPaths: [String] = []

        for item in items {
            guard let data = try? Data(contentsOf: item.url),
                  let plist = try? PropertyListSerialization.propertyList(
                    from: data, options: [], format: nil) as? [String: Any] else { continue }
            var args = plist["ProgramArguments"] as? [String] ?? []
            if let p = plist["Program"] as? String { args.insert(p, at: 0) }
            guard let exe = args.first(where: { $0.hasPrefix("/") }) else { continue }
            guard !FileManager.default.fileExists(atPath: exe) else { continue }

            let parent = URL(fileURLWithPath: exe).deletingLastPathComponent().path
            let cmd = "rm -f \(shellQuote(exe)); rmdir \(shellQuote(parent)) 2>/dev/null; true"
            if parent.hasPrefix("/Library/PrivilegedHelperTools") {
                privilegedScripts.append(cmd)
                privilegedPaths.append(exe)
            } else {
                plainPaths.append(exe)
                if let err = run(cmd, privileged: false) {
                    result.failed.append((exe, err))
                }
            }
        }

        for exe in plainPaths where !FileManager.default.fileExists(atPath: exe) {
            result.removed.append(exe)
        }

        if !privilegedScripts.isEmpty {
            let error = run(privilegedScripts.joined(separator: "; "), privileged: true)
            for exe in privilegedPaths {
                if FileManager.default.fileExists(atPath: exe) {
                    result.failed.append((exe, error ?? "未获得管理员授权"))
                } else {
                    result.removed.append(exe)
                }
            }
        }
        return result
    }

    /// 执行 shell 命令。返回 nil 表示成功，否则返回失败原因。
    /// - Parameter privileged: true 时经系统授权面板提权执行。
    private static func run(_ command: String, privileged: Bool) -> String? {
        if !privileged {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = ["-c", command]
            p.standardOutput = FileHandle.nullDevice
            p.standardError = FileHandle.nullDevice
            do { try p.run() } catch { return error.localizedDescription }
            p.waitUntilExit()
            return p.terminationStatus == 0 ? nil : "命令退出码 \(p.terminationStatus)"
        }

        let script = "do shell script \(appleScriptQuote(command)) with administrator privileges"
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", script]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        do {
            try p.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            if p.terminationStatus == 0 { return nil }
            let msg = String(data: data, encoding: .utf8) ?? "退出码 \(p.terminationStatus)"
            let trimmed = msg.trimmingCharacters(in: .whitespacesAndNewlines)
            // 用户取消授权时 osascript 报 -128。
            if trimmed.contains("-128") { return "已取消授权" }
            return trimmed.isEmpty ? "授权失败" : trimmed
        } catch {
            return error.localizedDescription
        }
    }

    static func shellQuote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func appleScriptQuote(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}

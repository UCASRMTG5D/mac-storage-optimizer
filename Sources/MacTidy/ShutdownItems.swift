import Foundation

struct LaunchItem: Identifiable, Hashable, Sendable {
    var id: String { url.path }
    let url: URL
    let size: Int64
}

enum LaunchItemScanner {
    /// 列出残留的第三方 LaunchDaemons / LaunchAgents 以及登录项。
    static func scan() -> [LaunchItem] {
        var out: [LaunchItem] = []
        let dirs = [
            "/Library/LaunchDaemons",
            "/Library/LaunchAgents",
            NSHomeDirectory() + "/Library/LaunchAgents"
        ]
        for d in dirs {
            guard let items = try? FileManager.default.contentsOfDirectory(atPath: d) else { continue }
            for f in items where f.hasSuffix(".plist") {
                let u = URL(fileURLWithPath: d).appendingPathComponent(f)
                out.append(LaunchItem(url: u, size: SizeScanner.size(of: u)))
            }
        }
        return out.sorted { $0.url.path < $1.url.path }
    }

    /// 检查 plist 里引用的可执行文件是否还真实存在——不存在即残留。
    static func isOrphan(_ item: LaunchItem) -> Bool {
        guard let data = try? Data(contentsOf: item.url),
              let plist = try? PropertyListSerialization.propertyList(
                from: data, options: [], format: nil) as? [String: Any] else { return false }
        let program = plist["Program"] as? String
        var args = plist["ProgramArguments"] as? [String] ?? []
        if let p = program { args.insert(p, at: 0) }
        guard let target = args.first(where: { $0.hasPrefix("/") }) else { return false }
        return !FileManager.default.fileExists(atPath: target)
    }
}

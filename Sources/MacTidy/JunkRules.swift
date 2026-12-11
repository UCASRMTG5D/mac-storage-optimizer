import Foundation

/// 一条清理规则。paths 支持 ~ 展开和单层通配。
struct JunkRule: Identifiable, Sendable {
    let id: String
    let title: String
    let note: String
    let risk: Risk
    let patterns: [String]
    let requiresSudo: Bool

    static func expand(_ pattern: String) -> [URL] {
        let p = (pattern as NSString).expandingTildeInPath
        if p.contains("*") {
            let dir = (p as NSString).deletingLastPathComponent
            let leaf = (p as NSString).lastPathComponent
            guard let items = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return [] }
            return items.filter { fnmatch(leaf, $0, 0) == 0 }
                .map { URL(fileURLWithPath: dir).appendingPathComponent($0) }
        }
        return [URL(fileURLWithPath: p)]
    }

    static let all: [JunkRule] = {
        let base: [JunkRule] = [
        .init(id: "trash", title: "废纸篓", note: "清空后立即释放空间",
              risk: .safe, patterns: ["~/.Trash/*"], requiresSudo: false),

        .init(id: "caches", title: "用户缓存 (Caches)",
              note: "App 会重建，个别 App 首次启动略慢",
              risk: .safe, patterns: ["~/Library/Caches/*"], requiresSudo: false),

        .init(id: "logs", title: "日志文件",
              note: "~/Library/Logs 下的运行日志",
              risk: .safe, patterns: ["~/Library/Logs/*"], requiresSudo: false),

        .init(id: "xcode-derived", title: "Xcode 编译产物",
              note: "DerivedData，重新编译即可恢复",
              risk: .safe, patterns: ["~/Library/Developer/Xcode/DerivedData/*"],
              requiresSudo: false),

        .init(id: "xcode-archives", title: "Xcode 归档",
              note: "已发布 App 的 .xcarchive，谨慎：无法再导出 dSYM",
              risk: .caution, patterns: ["~/Library/Developer/Xcode/Archives/*"],
              requiresSudo: false),

        .init(id: "ios-backup", title: "iOS 设备备份",
              note: "iPhone 本地备份，删除前确认无恢复需求",
              risk: .caution,
              patterns: ["~/Library/Application Support/MobileSync/Backup/*"],
              requiresSudo: false),

        .init(id: "simulators", title: "模拟器设备",
              note: "CoreSimulator 镜像，可重新下载",
              risk: .caution, patterns: ["~/Library/Developer/CoreSimulator/Devices/*"],
              requiresSudo: false),

        .init(id: "npm", title: "npm 缓存", note: "重新安装依赖时会重新下载",
              risk: .safe, patterns: ["~/.npm/_cacache"], requiresSudo: false),

        .init(id: "bun", title: "Bun 缓存", note: "包缓存",
              risk: .safe, patterns: ["~/.bun/install/cache"], requiresSudo: false),

        .init(id: "pnpm", title: "pnpm store", note: "包缓存，prune 更安全但这里整删",
              risk: .caution, patterns: ["~/Library/pnpm/store"], requiresSudo: false),

        .init(id: "pip", title: "pip 缓存", note: "Python 包缓存",
              risk: .safe, patterns: ["~/Library/Caches/pip"], requiresSudo: false),

        .init(id: "uv", title: "uv 缓存", note: "Python 包缓存",
              risk: .safe, patterns: ["~/.cache/uv"], requiresSudo: false),

        .init(id: "go", title: "Go 模块缓存", note: "重新下载即可",
              risk: .caution, patterns: ["~/go/pkg/mod"], requiresSudo: false),

        .init(id: "cargo", title: "Cargo 缓存", note: "Rust 依赖",
              risk: .caution, patterns: ["~/.cargo/registry"], requiresSudo: false),

        .init(id: "homebrew", title: "Homebrew 下载缓存",
              note: "已安装包的历史安装包",
              risk: .safe, patterns: ["~/Library/Caches/Homebrew"], requiresSudo: false),

        .init(id: "electron", title: "Electron 缓存", note: "打包工具缓存的运行时",
              risk: .safe, patterns: ["~/Library/Caches/electron"], requiresSudo: false),

        .init(id: "playwright", title: "Playwright 浏览器",
              note: "自动化测试浏览器内核",
              risk: .caution, patterns: ["~/Library/Caches/ms-playwright*"], requiresSudo: false),

        .init(id: "diagnostics", title: "系统诊断报告",
              note: "crash 报告与日志，位于 ~/Library/Logs/DiagnosticReports",
              risk: .safe, patterns: ["~/Library/Logs/DiagnosticReports/*"], requiresSudo: false),

        .init(id: "photos-renders", title: "照片图库渲染缓存",
              note: "删除后让「照片」重建缩略图/编辑预览，原始照片不受影响",
              risk: .safe,
              patterns: ["~/Pictures/Photos Library.photoslibrary/resources/renders/*"],
              requiresSudo: false),

        .init(id: "photos-ipodcache", title: "iPod Photo Cache",
              note: "Finder 同步到 iPhone 时的中间缓存，可安全删除",
              risk: .safe,
              patterns: ["~/Pictures/Photos Library.photoslibrary/iPod Photo Cache"],
              requiresSudo: false)
        ]

        // 照片访问关闭时，跳过所有位于 ~/Pictures 下的规则，
        // 避免统计或删除时触碰照片图库。
        guard PhotoAccess.isEnabled else {
            return base.filter { rule in
                !rule.patterns.contains { $0.contains("~/Pictures/") }
            }
        }
        return base
    }()
}

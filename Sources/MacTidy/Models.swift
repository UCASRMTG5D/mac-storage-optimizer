import Foundation

enum Risk: String, Sendable, CaseIterable, Identifiable {
    case safe
    case caution
    case danger

    var id: String { rawValue }

    var label: String {
        switch self {
        case .safe: return "可安全清理"
        case .caution: return "需确认"
        case .danger: return "高风险"
        }
    }

    var symbol: String {
        switch self {
        case .safe: return "checkmark.shield.fill"
        case .caution: return "exclamationmark.triangle.fill"
        case .danger: return "xmark.octagon.fill"
        }
    }
}

struct Finding: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let note: String
    let risk: Risk
    let urls: [URL]
    let size: Int64
}

struct LargeFile: Identifiable, Hashable, Sendable {
    let url: URL
    let size: Int64
    let modified: Date

    var id: URL { url }
}

struct DuplicateGroup: Identifiable, Hashable, Sendable {
    let hash: String
    let size: Int64
    let urls: [URL]

    var id: String { hash }
    var wasted: Int64 { size * Int64(max(0, urls.count - 1)) }
}

struct DiskStats: Sendable, Equatable {
    var total: Int64 = 0
    var free: Int64 = 0
    var importantFree: Int64 = 0

    var used: Int64 { max(0, total - free) }
    var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }
    var freeFraction: Double { total > 0 ? Double(free) / Double(total) : 0 }
}

extension Int64 {
    var bytesDescription: String {
        ByteCountFormatter.string(fromByteCount: self, countStyle: .file)
    }
}

extension URL {
    var displayPath: String {
        let home = NSHomeDirectory()
        let p = path
        if p == home { return "~" }
        if p.hasPrefix(home + "/") { return "~" + p.dropFirst(home.count) }
        return p
    }
}

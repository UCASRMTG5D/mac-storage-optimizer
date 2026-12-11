import Foundation
import SwiftUI
import AppKit

@MainActor
final class AppModel: ObservableObject {
    @Published var stats = DiskStatsReader.read()
    @Published var findings: [Finding] = []
    @Published var largeFiles: [LargeFile] = []
    @Published var duplicates: [DuplicateGroup] = []
    @Published var photos: PhotoLibraryReport?
    @Published var launchItems: [LaunchItem] = []
    @Published var orphans: Set<String> = []
    @Published var isScanning = false
    @Published var progressText = ""
    @Published var lastMessage: String?

    @Published var selectedFindings: Set<String> = []

    /// 首次启动自动扫描一次，之后由用户手动触发。
    var hasScanned = false

    /// 用户手动授权过的图库路径，持久化保存。
    @Published var libraryPath: String = UserDefaults.standard.string(forKey: "libraryPath") ?? ""

    func refreshStats() {
        stats = DiskStatsReader.read()
    }

    func scanAll() async {
        guard !isScanning else { return }
        isScanning = true
        lastMessage = nil
        progressText = "启动扫描"

        stats = DiskStatsReader.read()

        let junk = await runOffMain {
            JunkScanner.scan { _ in }
        }
        findings = junk
        progressText = "扫描大文件"
        largeFiles = await runOffMain {
            SizeScanner.largeFiles(
                under: [
                    URL(fileURLWithPath: NSHomeDirectory()),
                    URL(fileURLWithPath: "/Applications")
                ],
                minSize: 500 * 1024 * 1024)
        }
        // 照片图库读取受 PhotoAccess 开关控制。
        // 调试构建下该开关默认关闭：既不扫描 ~/Pictures，也不请求 TCC 权限。
        if PhotoAccess.isEnabled, let lib = resolvedLibrary(), !libraryPath.isEmpty {
            progressText = "分析照片图库"
            photos = await runOffMain { PhotosAnalyzer.analyze(lib) { _ in } }
        }
        let items = await runOffMain { LaunchItemScanner.scan() }
        launchItems = items
        var bad = Set<String>()
        for it in items where await runOffMain({ LaunchItemScanner.isOrphan(it) }) {
            bad.insert(it.id)
        }
        orphans = bad

        progressText = ""
        isScanning = false
        hasScanned = true
        refreshStats()
    }

    func scanDuplicates(roots: [URL], minSize: Int64) async {
        guard !isScanning else { return }
        isScanning = true
        progressText = "查找重复文件"
        duplicates = await runOffMain {
            DuplicateScanner.scan(roots: roots, minSize: minSize) { n in
                Task { @MainActor in self.progressText = "已检查 \(n) 个文件" }
            }
        }
        progressText = ""
        isScanning = false
    }

    func clean(_ finding: Finding) async -> Bool {
        isScanning = true
        progressText = "清理 \(finding.title)"
        let result = await runOffMain { JunkScanner.clean(finding) { _ in } }
        findings.removeAll { $0.id == finding.id }
        selectedFindings.remove(finding.id)
        progressText = ""
        isScanning = false
        hasScanned = true
        refreshStats()
        if result.errors.isEmpty {
            lastMessage = "已释放 \(result.removed.bytesDescription)"
            return true
        } else {
            lastMessage = "释放 \(result.removed.bytesDescription)，\(result.errors.count) 项失败：\(result.errors.prefix(2).joined(separator: "；"))"
            return false
        }
    }

    private func resolvedLibrary() -> URL? {
        guard PhotoAccess.isEnabled else { return nil }
        if !libraryPath.isEmpty {
            let u = URL(fileURLWithPath: libraryPath)
            if FileManager.default.fileExists(atPath: u.path) { return u }
        }
        return PhotosAnalyzer.defaultLibrary()
    }

    /// 让用户手动指定图库路径，绕过 TCC 对 ~/Pictures 的默认拦截。
    /// 照片访问被关闭时直接返回，不弹出任何面板。
    func requestPhotosAccess() async {
        guard PhotoAccess.isEnabled else {
            lastMessage = "照片图库读取已停用（开发调试构建）"
            return
        }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "选择 .photoslibrary 图库（只读分析，不会修改）"
        panel.directoryURL = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Pictures")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        libraryPath = url.path
        UserDefaults.standard.set(url.path, forKey: "libraryPath")
        isScanning = true
        progressText = "分析照片图库"
        photos = await runOffMain { PhotosAnalyzer.analyze(url) { _ in } }
        progressText = ""
        isScanning = false
    }

    func trashItems(_ urls: [URL]) -> (count: Int, size: Int64) {
        var n = 0
        var size: Int64 = 0
        for u in urls {
            let s = SizeScanner.size(of: u)
            if (try? FileManager.default.trashItem(at: u, resultingItemURL: nil)) != nil {
                n += 1
                size += s
            }
        }
        refreshStats()
        return (n, size)
    }

    private func runOffMain<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                cont.resume(returning: work())
            }
        }
    }
}

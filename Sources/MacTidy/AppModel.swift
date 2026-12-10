import Foundation
import SwiftUI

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

    private var deepScanned = false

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
        progressText = "分析照片图库"
        if let lib = PhotosAnalyzer.defaultLibrary() {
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
        refreshStats()
        if result.errors.isEmpty {
            lastMessage = "已释放 \(result.removed.bytesDescription)"
            return true
        } else {
            lastMessage = "释放 \(result.removed.bytesDescription)，\(result.errors.count) 项失败：\(result.errors.prefix(2).joined(separator: "；"))"
            return false
        }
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

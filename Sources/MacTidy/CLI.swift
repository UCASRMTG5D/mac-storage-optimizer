import Foundation

/// `MacTidy --scan` 无界面扫描，输出纯文本报告，便于脚本与自检。
enum CLI {
    static func shouldRun() -> Bool {
        CommandLine.arguments.contains("--scan")
    }

    static func run() -> Never {
        let args = CommandLine.arguments
        let stats = DiskStatsReader.read()
        print("=== 磁盘 ===")
        print("总量 \(stats.total.bytesDescription) / 已用 \(stats.used.bytesDescription) / 可用 \(stats.free.bytesDescription)")

        print("\n=== 可清理项 ===")
        var safeTotal: Int64 = 0
        var reviewTotal: Int64 = 0
        for f in JunkScanner.scan(JunkRule.all, progress: { _ in }) {
            let mark = f.risk == .safe ? "[安全]" : f.risk == .caution ? "[确认]" : "[高危]"
            print("\(mark) \(f.title.padding(toLength: 26, withPad: " ", startingAt: 0)) \(f.size.bytesDescription)")
            if f.risk == .safe { safeTotal += f.size } else { reviewTotal += f.size }
        }
        print("小计：安全 \(safeTotal.bytesDescription)，需确认 \(reviewTotal.bytesDescription)")

        if args.contains("--large") {
            print("\n=== 大文件 (>1GB) ===")
            let files = SizeScanner.largeFiles(
                under: [URL(fileURLWithPath: NSHomeDirectory())], minSize: 1_073_741_824)
            for f in files.prefix(25) {
                print("\(f.size.bytesDescription)\t\(f.url.displayPath)")
            }
        }

        if PhotoAccess.isEnabled, let lib = PhotosAnalyzer.defaultLibrary() {
            print("\n=== 照片图库 ===")
            let p = PhotosAnalyzer.analyze(lib) { _ in }
            print("总大小 \(p.totalSize.bytesDescription) / 原始 \(p.originalsSize.bytesDescription) / 渲染 \(p.rendersSize.bytesDescription)")
            print("资产 \(p.assetCount)，视频 \(p.videoCount)，实况 \(p.livePhotoCount)，回收站 \(p.trashedCount)")
            print(p.byYear.map { "\($0.year):\($0.count)" }.joined(separator: "  "))
        } else if !PhotoAccess.isEnabled {
            print("\n=== 照片图库 ===")
            print("已停用（PhotoAccess.isEnabled == false）")
        }

        print("\n=== 启动项残留 ===")
        for it in LaunchItemScanner.scan() where LaunchItemScanner.isOrphan(it) {
            print("孤立 \(it.url.path)")
        }
        exit(0)
    }
}

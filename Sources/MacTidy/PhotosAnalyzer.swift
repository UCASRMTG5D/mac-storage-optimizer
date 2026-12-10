import Foundation

struct PhotoLibraryReport: Sendable {
    var libraryURL: URL
    /// 非空表示图库因隐私权限无法读取，此时各项数值无意义。
    var deniedReason: String? = nil
    var totalSize: Int64 = 0
    var originalsSize: Int64 = 0
    var rendersSize: Int64 = 0
    var derivativesSize: Int64 = 0
    var ipodCacheSize: Int64 = 0
    var assetCount: Int = 0
    var trashedCount: Int = 0
    var videoCount: Int = 0
    var livePhotoCount: Int = 0
    var byYear: [(year: String, count: Int)] = []
    var duplicatedWatchItems: [String] = []
}

enum PhotosAnalyzer {
    static func defaultLibrary() -> URL? {
        let base = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Pictures")
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: base, includingPropertiesForKeys: nil) else { return nil }
        return items.first { $0.pathExtension == "photoslibrary" }
    }

    static func analyze(_ library: URL, progress: @Sendable (String) -> Void) -> PhotoLibraryReport {
        var r = PhotoLibraryReport(libraryURL: library)
        if let reason = AccessProbe.unreadableReason(library) {
            r.deniedReason = reason
            return r
        }
        progress("统计图库体积")
        r.totalSize = SizeScanner.size(of: library)
        r.originalsSize = SizeScanner.size(of: library.appendingPathComponent("originals"))
        r.rendersSize = SizeScanner.size(of: library.appendingPathComponent("resources/renders"))
        r.derivativesSize = SizeScanner.size(of: library.appendingPathComponent("resources/derivatives"))
        r.ipodCacheSize = SizeScanner.size(of: library.appendingPathComponent("iPod Photo Cache"))

        let db = library.appendingPathComponent("database/Photos.sqlite")
        guard FileManager.default.fileExists(atPath: db.path) else { return r }

        progress("读取照片数据库")
        // 复制到临时目录，避免锁定正在使用的图库
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("mactidy-photos-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: tmp) }
        guard (try? FileManager.default.copyItem(at: db, to: tmp)) != nil else { return r }

        func query(_ sql: String) -> [String] {
            guard let out = runSQLite(tmp.path, sql) else { return [] }
            return out.split(separator: "\n").map(String.init)
        }

        if let v = query("select count(*) from ZASSET;").first, let n = Int(v) { r.assetCount = n }
        if let v = query("select count(*) from ZASSET where ZTRASHEDSTATE=1;").first, let n = Int(v) {
            r.trashedCount = n
        }
        if let v = query("select count(*) from ZASSET where ZKIND=1;").first, let n = Int(v) { r.videoCount = n }
        if let v = query("select count(*) from ZASSET where ZKINDSUBTYPE=2;").first, let n = Int(v) {
            r.livePhotoCount = n
        }
        r.byYear = query("""
        select strftime('%Y',datetime(ZDATECREATED+978307200,'unixepoch','localtime')) y, count(*)
        from ZASSET group by y order by y;
        """).compactMap { line in
            let p = line.split(separator: "|")
            guard p.count == 2, let n = Int(p[1]) else { return nil }
            return (String(p[0]), n)
        }
        return r
    }

    static func runSQLite(_ dbPath: String, _ sql: String) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        p.arguments = [dbPath, sql]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        p.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)
    }
}

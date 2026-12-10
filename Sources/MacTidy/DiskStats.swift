import Foundation

enum DiskStatsReader {
    static func read(at path: String = NSHomeDirectory()) -> DiskStats {
        let url = URL(fileURLWithPath: path)
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]
        guard let v = try? url.resourceValues(forKeys: keys) else { return DiskStats() }
        return DiskStats(
            total: Int64(v.volumeTotalCapacity ?? 0),
            free: Int64(v.volumeAvailableCapacity ?? 0),
            importantFree: v.volumeAvailableCapacityForImportantUsage ?? 0
        )
    }

    /// 通过 df 确认，用于交叉校验 FileManager 读数。
    static func dfLine() -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/df")
        p.arguments = ["-h", "/System/Volumes/Data"]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        p.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let text = String(data: data, encoding: .utf8) ?? ""
        let lines = text.split(separator: "\n").map(String.init)
        return lines.count > 1 ? lines[1] : nil
    }
}

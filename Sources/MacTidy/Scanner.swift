import Foundation

/// 目录体积统计，使用 st_blocks 以反映实际占用（含 APFS 压缩/克隆前口径）。
/// 判断目录是否因隐私权限（TCC）被拒绝访问。
enum AccessProbe {
    /// 返回 nil 表示可读；否则给出原因描述。
    static func unreadableReason(_ url: URL) -> String? {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else {
            return "路径不存在"
        }
        guard isDir.boolValue else { return nil }
        do {
            _ = try FileManager.default.contentsOfDirectory(atPath: url.path)
            return nil
        } catch {
            let ns = error as NSError
            if ns.domain == NSCocoaErrorDomain,
               ns.code == NSFileReadNoPermissionError || ns.code == 257 {
                return "需要授权访问"
            }
            return ns.localizedDescription
        }
    }
}

enum SizeScanner {
    /// 统计结果是「不值得展示」还是「被拒绝」，调用方据此区分。
    static func sizeWithAccess(_ url: URL) -> (size: Int64, denied: Bool) {
        let denied = AccessProbe.unreadableReason(url) != nil
        return (denied ? 0 : size(of: url), denied)
    }

    static func size(of url: URL) -> Int64 {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        if !isDir.boolValue { return allocatedSize(url) }
        guard let e = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey],
            options: [.skipsHiddenFiles],
            errorHandler: { _, _ in true }
        ) else { return 0 }
        var total: Int64 = 0
        for case let f as URL in e {
            total += allocatedSize(f)
        }
        return total
    }

    static func allocatedSize(_ url: URL) -> Int64 {
        var st = stat()
        guard lstat(url.path, &st) == 0 else { return 0 }
        if (st.st_mode & S_IFMT) == S_IFDIR { return 0 }
        return Int64(st.st_blocks) * 512
    }

    /// 递归收集超过阈值的普通文件。
    static func largeFiles(under roots: [URL], minSize: Int64, limit: Int = 300) -> [LargeFile] {
        var out: [LargeFile] = []
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileAllocatedSizeKey, .totalFileAllocatedSizeKey,
                                      .contentModificationDateKey, .isPackageKey]
        for root in roots {
            guard let e = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles],
                errorHandler: { _, _ in true }
            ) else { continue }
            for case let f as URL in e {
                guard let v = try? f.resourceValues(forKeys: Set(keys)),
                      v.isRegularFile == true else { continue }
                let size = Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
                if size >= minSize {
                    out.append(LargeFile(url: f, size: size,
                                         modified: v.contentModificationDate ?? .distantPast))
                }
            }
        }
        return Array(out.sorted { $0.size > $1.size }.prefix(limit))
    }
}

enum JunkScanner {
    static func scan(_ rules: [JunkRule] = JunkRule.all, progress: @Sendable (String) -> Void) -> [Finding] {
        var findings: [Finding] = []
        for rule in rules {
            progress(rule.title)
            var urls: [URL] = []
            var total: Int64 = 0
            for pattern in rule.patterns {
                for url in JunkRule.expand(pattern) {
                    let s = SizeScanner.size(of: url)
                    if s > 0 {
                        urls.append(url)
                        total += s
                    }
                }
            }
            if total > 0 {
                findings.append(Finding(id: rule.id, title: rule.title, note: rule.note,
                                        risk: rule.risk, urls: urls, size: total))
            }
        }
        return findings.sorted { $0.size > $1.size }
    }

    /// 清空废纸篓与各缓存目录内容，但保留目录本身。
    static func clean(_ finding: Finding, progress: @Sendable (String) -> Void) -> (removed: Int64, errors: [String]) {
        let fm = FileManager.default
        var removed: Int64 = 0
        var errors: [String] = []
        for url in finding.urls {
            progress(url.lastPathComponent)
            let before = SizeScanner.size(of: url)
            do {
                try fm.removeItem(at: url)
                removed += before
            } catch {
                errors.append("\(url.displayPath): \(error.localizedDescription)")
            }
        }
        return (removed, errors)
    }
}

/// 基于「大小相同 + 首尾块 MD5」的重复文件检测，避免全量读取。
enum DuplicateScanner {
    static func scan(roots: [URL], minSize: Int64, maxFiles: Int = 40000,
                     progress: @Sendable (Int) -> Void) -> [DuplicateGroup] {
        var bySize: [Int64: [URL]] = [:]
        var seen = 0
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        for root in roots {
            guard let e = FileManager.default.enumerator(
                at: root, includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                errorHandler: { _, _ in true }
            ) else { continue }
            for case let f as URL in e {
                if seen >= maxFiles { break }
                guard let v = try? f.resourceValues(forKeys: Set(keys)),
                      v.isRegularFile == true,
                      let s = v.fileSize, Int64(s) >= minSize else { continue }
                bySize[Int64(s), default: []].append(f)
                seen += 1
                if seen % 500 == 0 { progress(seen) }
            }
        }
        var groups: [DuplicateGroup] = []
        for (size, urls) in bySize where urls.count > 1 {
            var byHash: [String: [URL]] = [:]
            for u in urls {
                guard let h = partialHash(u, size: size) else { continue }
                byHash[h, default: []].append(u)
            }
            for (h, list) in byHash where list.count > 1 {
                groups.append(DuplicateGroup(hash: h, size: size, urls: list.sorted { $0.path < $1.path }))
            }
        }
        return groups.sorted { $0.wasted > $1.wasted }
    }

    /// 读取头部 64KB + 尾部 64KB 做 MD5；小文件直接全读。
    static func partialHash(_ url: URL, size: Int64) -> String? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        let chunk: Int64 = 65536
        var data = Data()
        if size <= chunk * 2 {
            data = (try? fh.read(upToCount: Int(size))) ?? Data()
        } else {
            data += (try? fh.read(upToCount: Int(chunk))) ?? Data()
            try? fh.seek(toOffset: UInt64(size - chunk))
            data += (try? fh.read(upToCount: Int(chunk))) ?? Data()
        }
        guard !data.isEmpty else { return nil }
        return MD5Hex.digest(data) + "-\(size)"
    }
}

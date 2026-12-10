import SwiftUI
import AppKit

struct JunkPane: View {
    @ObservedObject var model: AppModel
    @State private var confirming: Finding?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.findings.isEmpty {
                EmptyState(icon: "checkmark.circle",
                           title: model.isScanning ? "正在扫描…" : "没有可清理项",
                           note: model.isScanning ? "统计各目录体积中" : "点右上角「重新扫描」重新检查")
            } else {
                ForEach(model.findings) { f in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: f.risk.symbol)
                            .foregroundStyle(color(f.risk))
                            .font(.system(size: 16))
                            .frame(width: 20)
                            .padding(.top, 1)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(f.title).font(.system(size: 13, weight: .semibold))
                                Text(f.risk.label)
                                    .font(.system(size: 9, weight: .medium))
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(color(f.risk).opacity(0.15), in: Capsule())
                                    .foregroundStyle(color(f.risk))
                            }
                            Text(f.note)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Text(f.urls.prefix(2).map(\.displayPath).joined(separator: "    "))
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Text(f.size.bytesDescription)
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                        Button("清理") { confirming = f }
                            .disabled(model.isScanning)
                    }
                    .padding(13)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.separator.opacity(0.6)))
                }
            }
        }
        .confirmationDialog("确认清理「\(confirming?.title ?? "")」？",
                            isPresented: Binding(get: { confirming != nil },
                                                 set: { if !$0 { confirming = nil } })) {
            Button("清理 \(confirming?.size.bytesDescription ?? "")", role: .destructive) {
                if let f = confirming { Task { _ = await model.clean(f) } }
                confirming = nil
            }
            Button("取消", role: .cancel) { confirming = nil }
        } message: {
            Text("文件将被直接删除，不进入废纸篓。")
        }
    }

    private func color(_ r: Risk) -> Color {
        switch r {
        case .safe: return .green
        case .caution: return .orange
        case .danger: return .red
        }
    }
}

struct LargePane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if model.largeFiles.isEmpty {
                EmptyState(icon: "doc.zipper", title: "没有超过 500MB 的文件",
                           note: model.isScanning ? "扫描中" : "或尚未扫描")
            } else {
                ForEach(model.largeFiles) { f in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(f.url.lastPathComponent)
                                .font(.system(size: 12))
                                .lineLimit(1)
                            Text(f.url.deletingLastPathComponent().displayPath)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Text(f.modified.formatted(date: .abbreviated, time: .omitted))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        Text(f.size.bytesDescription)
                            .font(.system(size: 12, weight: .medium))
                            .monospacedDigit()
                            .frame(width: 74, alignment: .trailing)
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([f.url])
                        } label: {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.borderless)
                        .help("在访达中显示")
                    }
                    .padding(.vertical, 7)
                    .padding(.horizontal, 4)
                    Divider()
                }
            }
        }
    }
}

struct LaunchPane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.launchItems.isEmpty {
                EmptyState(icon: "gearshape.2", title: "未发现启动项", note: "或尚未扫描")
            } else {
                Text("灰色为正常条目；红色表示 plist 指向的可执行文件已不存在，属于卸载残留。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                ForEach(model.launchItems) { it in
                    let orphan = model.orphans.contains(it.id)
                    HStack(spacing: 9) {
                        Image(systemName: orphan ? "exclamationmark.triangle.fill" : "checkmark.circle")
                            .foregroundStyle(orphan ? .orange : .secondary)
                            .font(.system(size: 12))
                            .frame(width: 16)
                        Text(it.url.lastPathComponent)
                            .font(.system(size: 12, weight: orphan ? .medium : .regular))
                        Spacer(minLength: 8)
                        Text(it.url.deletingLastPathComponent().path)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 5)
                    .padding(.horizontal, 4)
                    Divider()
                }
            }
        }
    }
}

/// 统一的空状态占位，避免面板打开时一片空白。
struct EmptyState: View {
    let icon: String
    let title: String
    let note: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.system(size: 13, weight: .medium))
            Text(note)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 54)
    }
}

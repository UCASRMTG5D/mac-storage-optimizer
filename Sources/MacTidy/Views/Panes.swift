import SwiftUI
import AppKit

struct JunkPane: View {
    @ObservedObject var model: AppModel
    @State private var confirming: Finding?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.findings.isEmpty {
                Text("没有扫描到可清理项，或尚未扫描。").foregroundStyle(.secondary)
            }
            ForEach(model.findings) { f in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: f.risk.symbol)
                        .foregroundStyle(color(f.risk))
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(f.title).font(.headline)
                            Text(f.risk.label)
                                .font(.caption2)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(color(f.risk).opacity(0.15), in: Capsule())
                        }
                        Text(f.note).font(.callout).foregroundStyle(.secondary)
                        Text(f.urls.prefix(3).map(\.displayPath).joined(separator: "   "))
                            .font(.caption).foregroundStyle(.tertiary).lineLimit(1)
                    }
                    Spacer()
                    Text(f.size.bytesDescription).monospacedDigit().font(.callout.weight(.medium))
                    Button("清理") { confirming = f }
                        .disabled(model.isScanning)
                }
                .padding(12)
                .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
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
        VStack(alignment: .leading, spacing: 10) {
            Text("超过 500MB 的文件，按体积降序。点击行在访达中显示。")
                .font(.caption).foregroundStyle(.secondary)
            ForEach(model.largeFiles) { f in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(f.url.lastPathComponent).font(.callout)
                        Text(f.url.deletingLastPathComponent().displayPath)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Text(f.modified.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption).foregroundStyle(.secondary)
                    Text(f.size.bytesDescription).monospacedDigit().font(.callout)
                    Button("显示") { NSWorkspace.shared.activateFileViewerSelecting([f.url]) }
                        .buttonStyle(.borderless)
                }
                .padding(.vertical, 5)
                Divider()
            }
        }
    }
}

struct LaunchPane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("标红的条目其可执行文件已不存在，属于卸载残留。")
                .font(.caption).foregroundStyle(.secondary)
            ForEach(model.launchItems) { it in
                HStack {
                    Image(systemName: model.orphans.contains(it.id)
                          ? "exclamationmark.triangle.fill" : "checkmark.circle")
                        .foregroundStyle(model.orphans.contains(it.id) ? .red : .secondary)
                    Text(it.url.lastPathComponent).font(.callout)
                    Spacer()
                    Text(it.url.deletingLastPathComponent().path)
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
    }
}

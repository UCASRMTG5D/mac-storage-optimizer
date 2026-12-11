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
    @State private var selected: Set<String> = []
    @State private var pendingDelete: [LaunchItem] = []
    @State private var showConfirm = false
    @State private var busy = false

    private var orphanItems: [LaunchItem] {
        model.launchItems.filter { model.orphans.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.launchItems.isEmpty {
                EmptyState(icon: "gearshape.2", title: "未发现启动项", note: "或尚未扫描")
            } else {
                header
                Text("灰色为正常条目；红色表示 plist 指向的可执行文件已不存在，属于卸载残留。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                list
                footer
            }
        }
        .confirmationDialog(
            "确认删除 \(pendingDelete.count) 个启动项？",
            isPresented: $showConfirm,
            titleVisibility: .visible
        ) {
            Button("删除并卸载", role: .destructive) { performDelete() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将先从 launchd 卸载，再删除对应 plist 文件。系统级项目（/Library 下）需要输入管理员密码。\n\n" + pendingDelete.map(\.url.lastPathComponent).joined(separator: "\n"))
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("共 \(model.launchItems.count) 项，其中残留 \(orphanItems.count) 项")
                .font(.system(size: 12, weight: .medium))
            Spacer()
            if !selected.isEmpty {
                Text("已选 \(selected.count) 项")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Button {
                // 已全选则取消，否则全选残留项。
                let ids = Set(orphanItems.map(\.id))
                if ids.isSubset(of: selected) {
                    selected.subtract(ids)
                } else {
                    selected.formUnion(ids)
                }
            } label: {
                Text(selected.count == orphanItems.count && !orphanItems.isEmpty
                     ? "取消全选" : "全选残留")
                    .font(.system(size: 11))
            }
            .controlSize(.small)
            .disabled(orphanItems.isEmpty)
            Button {
                pendingDelete = model.launchItems.filter { selected.contains($0.id) }
                guard !pendingDelete.isEmpty else { return }
                showConfirm = true
            } label: {
                Label(selected.isEmpty ? "删除…" : "删除选中 \(selected.count) 项",
                      systemImage: "trash")
                    .font(.system(size: 11))
            }
            .controlSize(.small)
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(selected.isEmpty || busy)
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(model.launchItems) { it in
                    let orphan = model.orphans.contains(it.id)
                    HStack(spacing: 9) {
                        Toggle("", isOn: Binding(
                            get: { selected.contains(it.id) },
                            set: { on in
                                if on { selected.insert(it.id) } else { selected.remove(it.id) }
                            }
                        ))
                        .toggleStyle(.checkbox)
                        .labelsHidden()
                        Image(systemName: orphan ? "exclamationmark.triangle.fill" : "checkmark.circle")
                            .foregroundStyle(orphan ? .orange : .secondary)
                            .font(.system(size: 12))
                            .frame(width: 16)
                        Text(it.url.lastPathComponent)
                            .font(.system(size: 12, weight: orphan ? .medium : .regular))
                        if orphan {
                            Text("残留")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.orange)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.orange.opacity(0.15), in: Capsule())
                        }
                        Spacer(minLength: 8)
                        Text(it.url.deletingLastPathComponent().path)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 5)
                    .padding(.horizontal, 4)
                    .background(selected.contains(it.id) ? Color.accentColor.opacity(0.10) : .clear)
                    Divider()
                }
            }
        }
        .frame(maxHeight: 420)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if busy {
                ProgressView().controlSize(.small)
                Text("正在删除…").font(.system(size: 11)).foregroundStyle(.secondary)
            } else if let msg = model.lastMessage {
                Text(msg).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                cleanExecutables()
            } label: {
                Label("清理孤儿可执行文件", systemImage: "scissors")
                    .font(.system(size: 11))
            }
            .controlSize(.small)
            .disabled(busy || orphanItems.isEmpty)
            .help("删除已卸载应用遗留的可执行文件（如 /Library/PrivilegedHelperTools 下的残留）")
        }
    }

    /// 清理孤儿可执行文件：这些文件已无对应 App，删除不影响任何在用程序。
    private func cleanExecutables() {
        let targets = orphanItems
        busy = true
        Task {
            let res = await Task.detached(priority: .userInitiated) {
                LaunchItemRemover.removeOrphanExecutables(targets)
            }.value
            await MainActor.run {
                if res.removed.isEmpty && res.failed.isEmpty {
                    model.lastMessage = "没有可清理的孤儿可执行文件"
                } else if res.removed.isEmpty {
                    model.lastMessage = "清理失败：\(res.failed[0].reason)"
                } else {
                    model.lastMessage = "已清理 \(res.removed.count) 个孤儿可执行文件"
                }
                busy = false
            }
        }
    }

    private func performDelete() {
        let targets = pendingDelete
        busy = true
        Task {
            let res = await Task.detached(priority: .userInitiated) {
                LaunchItemRemover.remove(targets, alsoRemoveExecutables: false)
            }.value
            await MainActor.run {
                // 只移除真正从磁盘消失的项，失败的保留在列表里，避免界面假装成功。
                let gone = Set(res.removed)
                let removedIDs = Set(targets.filter {
                    gone.contains($0.url.lastPathComponent)
                }.map(\.id))
                model.launchItems.removeAll { removedIDs.contains($0.id) }
                for id in removedIDs { model.orphans.remove(id) }
                selected.subtract(removedIDs)
                model.lastMessage = res.summary
                busy = false
                pendingDelete = []
            }
        }
    }
}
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

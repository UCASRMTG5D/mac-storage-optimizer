import SwiftUI
import AppKit

struct DuplicatePane: View {
    @ObservedObject var model: AppModel
    @State private var rootsText = NSHomeDirectory()
    @State private var minSizeMB: Double = 1
    @State private var keepSelection: [String: URL] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox("扫描范围") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        TextField("目录", text: $rootsText)
                            .textFieldStyle(.roundedBorder)
                        Button("选择…") { pick() }
                    }
                    HStack(spacing: 16) {
                        Text("最小体积")
                        Slider(value: $minSizeMB, in: 0.1...500)
                            .frame(width: 220)
                        Text("\(Int(minSizeMB)) MB").monospacedDigit()
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("开始查重") {
                            let roots = rootsText.split(separator: " ").map {
                                URL(fileURLWithPath: (String($0) as NSString).expandingTildeInPath)
                            }
                            Task { await model.scanDuplicates(roots: roots, minSize: Int64(minSizeMB * 1_048_576)) }
                        }
                        .disabled(model.isScanning)
                    }
                    Text("默认同大小 + 首尾各 64KB 摘要比对。跨盘复制、下载副本最容易命中。")
                        .font(.caption).foregroundStyle(.secondary)
                }.padding(6)
            }

            if !model.duplicates.isEmpty {
                let total = model.duplicates.reduce(Int64(0)) { $0 + $1.wasted }
                HStack {
                    Text("\(model.duplicates.count) 组重复，可回收 \(total.bytesDescription)")
                        .font(.headline)
                    Spacer()
                    Button("把每组只保留第一个") {
                        keepSelection.removeAll()
                        for g in model.duplicates { keepSelection[g.id] = g.urls.first }
                    }
                }
                ForEach(model.duplicates) { g in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("\(g.urls.count) 个相同文件 · 每个 \(g.size.bytesDescription)")
                                .font(.callout.weight(.medium))
                            Spacer()
                            Text("可回收 \(g.wasted.bytesDescription)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        ForEach(g.urls, id: \.self) { u in
                            HStack {
                                Image(systemName: keepSelection[g.id] == u
                                      ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(keepSelection[g.id] == u ? .green : .secondary)
                                Text(u.displayPath).font(.caption).lineLimit(1)
                                Spacer()
                                Button("显示") { NSWorkspace.shared.activateFileViewerSelecting([u]) }
                                    .buttonStyle(.borderless).font(.caption)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { keepSelection[g.id] = u }
                        }
                    }
                    .padding(12)
                    .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    private func pick() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            rootsText = panel.urls.map(\.path).joined(separator: " ")
        }
    }
}

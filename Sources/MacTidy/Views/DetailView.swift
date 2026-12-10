import SwiftUI

struct DetailView: View {
    let panel: Panel
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HeaderBar(panel: panel, model: model)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    switch panel {
                    case .overview: OverviewPane(model: model)
                    case .junk: JunkPane(model: model)
                    case .large: LargePane(model: model)
                    case .duplicates: DuplicatePane(model: model)
                    case .photos: PhotosPane(model: model)
                    case .launch: LaunchPane(model: model)
                    }
                }
                .padding(26)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

/// 顶部操作条：标题在左，主行动按钮在右侧显眼位置。
struct HeaderBar: View {
    let panel: Panel
    @ObservedObject var model: AppModel
    @State private var hover = false

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 1) {
                Text(panel.title)
                    .font(.system(size: 17, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if model.isScanning {
                HStack(spacing: 7) {
                    ProgressView().controlSize(.small)
                    Text(model.progressText.isEmpty ? "扫描中…" : model.progressText)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: 190, alignment: .trailing)
                }
            } else if let msg = model.lastMessage {
                Text(msg)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: 230, alignment: .trailing)
            }

            Button {
                Task { await model.scanAll() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                    Text("重新扫描")
                        .font(.system(size: 12, weight: .semibold))
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.accentColor.opacity(model.isScanning ? 0.35 : (hover ? 1.0 : 0.9)))
                )
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .disabled(model.isScanning)
            .onHover { hover = $0 }
            .help("重新扫描全部磁盘数据")
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 11)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Rectangle().fill(.separator).frame(height: 1)
        }
    }

    private var subtitle: String {
        switch panel {
        case .overview: return "磁盘占用概览与扫描状态"
        case .junk: return "缓存、日志与可再生数据"
        case .large: return "按体积排序的大文件"
        case .duplicates: return "跨目录的重复内容"
        case .photos: return "图库结构与可重建缓存"
        case .launch: return "已卸载应用的启动项残留"
        }
    }
}

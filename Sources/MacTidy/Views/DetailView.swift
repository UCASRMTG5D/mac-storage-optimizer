import SwiftUI

struct DetailView: View {
    let section: ContentView.Section
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switch section {
                case .overview: OverviewPane(model: model)
                case .junk: JunkPane(model: model)
                case .large: LargePane(model: model)
                case .duplicates: DuplicatePane(model: model)
                case .photos: PhotosPane(model: model)
                case .launch: LaunchPane(model: model)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(.background)
        .safeAreaInset(edge: .top) { header }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text(section.rawValue).font(.title2.bold())
            if model.isScanning {
                ProgressView().controlSize(.small)
                Text(model.progressText).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if let m = model.lastMessage {
                Text(m).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            }
            if section != .overview && section != .duplicates {
                Button("全部扫描") { Task { await model.scanAll() } }
                    .disabled(model.isScanning)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(.bar)
    }
}

struct StatCard: View {
    let title: String
    let value: String
    var tint: Color = .accentColor
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.weight(.semibold)).foregroundStyle(tint)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 10))
    }
}

struct OverviewPane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let reclaimable = model.findings.filter { $0.risk == .safe }.reduce(Int64(0)) { $0 + $1.size }
        let review = model.findings.filter { $0.risk != .safe }.reduce(Int64(0)) { $0 + $1.size }

        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                StatCard(title: "总容量", value: model.stats.total.bytesDescription)
                StatCard(title: "已用", value: model.stats.used.bytesDescription, tint: .orange)
                StatCard(title: "可用", value: model.stats.free.bytesDescription, tint: .green)
                StatCard(title: "可直接清理", value: reclaimable.bytesDescription, tint: .blue)
            }

            ProgressView(value: model.stats.usedFraction)
                .tint(.orange)
                .scaleEffect(y: 2)

            GroupBox("扫描状态") {
                VStack(alignment: .leading, spacing: 8) {
                    if model.findings.isEmpty && !model.isScanning {
                        Text("尚未扫描。点右上角「重新扫描」开始。")
                            .foregroundStyle(.secondary)
                    } else {
                        LabeledContent("可清理项", value: "\(model.findings.count) 组 / \(reclaimable.bytesDescription) 安全")
                        LabeledContent("需确认项", value: review.bytesDescription)
                        LabeledContent("超过 500MB 的文件", value: "\(model.largeFiles.count) 个")
                        if let p = model.photos {
                            LabeledContent("照片图库", value: p.totalSize.bytesDescription)
                        }
                    }
                }
                .padding(4)
            }

            Text("说明：本工具只读扫描，任何删除动作都需要你逐项点击确认。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

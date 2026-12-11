import SwiftUI
import Charts

struct PhotosPane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if !PhotoAccess.isEnabled {
                disabledState
            } else if let p = model.photos, let reason = p.deniedReason {
                PermissionNotice(
                    subject: "照片图库",
                    reason: reason,
                    path: p.libraryURL.path,
                    hint: "在「系统设置 › 隐私与安全性 › 文件与文件夹」中勾选 MacTidy，或点下方按钮手动选择图库。"
                ) {
                    Task { await model.requestPhotosAccess() }
                }
            } else if let p = model.photos {
                HStack(spacing: 12) {
                    StatCard(title: "图库总大小", value: p.totalSize.bytesDescription)
                    StatCard(title: "原始文件", value: p.originalsSize.bytesDescription)
                    StatCard(title: "渲染缓存", value: p.rendersSize.bytesDescription, tint: .blue)
                    StatCard(title: "同步缓存", value: p.ipodCacheSize.bytesDescription, tint: .orange)
                }

                GroupBox("图库构成") {
                    VStack(alignment: .leading, spacing: 8) {
                        LabeledContent("照片/视频总数", value: "\(p.assetCount)")
                        LabeledContent("其中视频", value: "\(p.videoCount)")
                        LabeledContent("其中实况照片", value: "\(p.livePhotoCount)")
                        LabeledContent("回收站中（未清空）", value: "\(p.trashedCount) 项")
                        LabeledContent("派生缩略图", value: p.derivativesSize.bytesDescription)
                    }.padding(4)
                }

                if !p.byYear.isEmpty {
                    GroupBox("按年份分布") {
                        Chart {
                            ForEach(p.byYear, id: \.year) { row in
                                BarMark(x: .value("年份", row.year), y: .value("数量", row.count))
                            }
                        }
                        .frame(height: 200)
                        .padding(8)
                    }
                }

                if let render = model.findings.first(where: { $0.id == "photos-renders" }) {
                    GroupBox("可重建的缓存") {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("渲染缓存 \(render.size.bytesDescription)").font(.callout)
                                Text("删除后照片 App 会按需重建缩略图，原始照片不受影响。")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("清理") { Task { _ = await model.clean(render) } }
                                .disabled(model.isScanning)
                        }.padding(4)
                    }
                }
            } else {
                VStack(alignment: .center, spacing: 12) {
                    Text("尚未读取照片图库").foregroundStyle(.secondary)
                    Button("选择图库…") {
                        Task { await model.requestPhotosAccess() }
                    }
                    .controlSize(.small)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
    }

    /// 照片访问关闭时的占位说明。
    private var disabledState: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                Text("照片图库读取已停用")
                    .font(.system(size: 13, weight: .semibold))
            }
            Text(PhotoAccess.disabledExplanation)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.secondary.opacity(0.25)))
    }
}

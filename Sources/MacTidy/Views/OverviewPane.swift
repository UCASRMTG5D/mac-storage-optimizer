import SwiftUI

struct StatCard: View {
    let title: String
    let value: String
    var tint: Color = .primary
    var caption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(tint)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if let caption {
                Text(caption)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator.opacity(0.6)))
    }
}

struct OverviewPane: View {
    @ObservedObject var model: AppModel

    private var reclaimable: Int64 {
        model.findings.filter { $0.risk == .safe }.reduce(0) { $0 + $1.size }
    }
    private var review: Int64 {
        model.findings.filter { $0.risk != .safe }.reduce(0) { $0 + $1.size }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                StatCard(title: "总容量", value: model.stats.total.bytesDescription)
                StatCard(title: "已使用", value: model.stats.used.bytesDescription, tint: .orange)
                StatCard(title: "可用", value: model.stats.free.bytesDescription, tint: .green)
                StatCard(title: "可回收", value: reclaimable.bytesDescription, tint: .blue,
                         caption: "另有 \(review.bytesDescription) 需确认")
            }

            UsageBar(stats: model.stats)

            HStack(alignment: .top, spacing: 12) {
                InfoBox(title: "扫描结果") {
                    LabeledContent("可清理分组", value: "\(model.findings.count) 组")
                    LabeledContent("仅安全项", value: reclaimable.bytesDescription)
                    LabeledContent("需确认项", value: review.bytesDescription)
                    LabeledContent("大文件 (>500MB)", value: "\(model.largeFiles.count) 个")
                    if !PhotoAccess.isEnabled {
                        LabeledContent("照片图库", value: "已停用")
                    } else if let p = model.photos {
                        if let reason = p.deniedReason {
                            LabeledContent("照片图库", value: reason)
                        } else {
                            LabeledContent("照片图库", value: p.totalSize.bytesDescription)
                            LabeledContent("其中可重建缓存",
                                           value: (p.rendersSize + p.derivativesSize).bytesDescription)
                        }
                    }
                    LabeledContent("启动项残留", value: "\(model.orphans.count) 项")
                }

                InfoBox(title: "使用方式") {
                    BulletRow("「可清理项」按风险分三级，绿色删了会自动重建")
                    BulletRow("「大文件」列出 >500MB 的文件，可直接在访达定位")
                    BulletRow("「重复文件」需手动指定范围后开始查重")
                    BulletRow("「照片图库」只处理渲染缓存，原始照片永不触碰")
                    BulletRow("所有删除都需要二次确认，本工具不代跑 sudo")
                }
            }

            if let p = model.photos, !p.byYear.isEmpty {
                InfoBox(title: "照片按年份分布") {
                    YearBars(rows: p.byYear)
                }
            }
        }
    }
}

/// 分段式占用条，比单色进度条更能提示压力点。
struct UsageBar: View {
    let stats: DiskStats

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color.secondary.opacity(0.14))
                    RoundedRectangle(cornerRadius: 5)
                        .fill(
                            LinearGradient(
                                colors: [tint.opacity(0.85), tint],
                                startPoint: .leading, endPoint: .trailing)
                        )
                        .frame(width: max(0, geo.size.width * stats.usedFraction))
                }
            }
            .frame(height: 10)

            HStack {
                Text(percentText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(tint)
                    .monospacedDigit()
                Spacer()
                Text("可用 \(stats.free.bytesDescription)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }

    private var percentText: String {
        String(format: "已用 %.0f%%", stats.usedFraction * 100)
    }

    private var tint: Color {
        stats.usedFraction > 0.9 ? .red : stats.usedFraction > 0.78 ? .orange : .accentColor
    }
}

struct InfoBox<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 7) {
                content
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator.opacity(0.6)))
    }
}

struct BulletRow: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            Circle()
                .fill(Color.secondary.opacity(0.4))
                .frame(width: 3.5, height: 3.5)
                .padding(.top, 5)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 轻量年份条形图，不依赖 Charts 框架，窄窗口下也不会挤压。
struct YearBars: View {
    let rows: [(year: String, count: Int)]
    private var maxCount: Int { rows.map(\.count).max() ?? 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(rows, id: \.year) { row in
                HStack(spacing: 8) {
                    Text(row.year)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .frame(width: 34, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(Color.secondary.opacity(0.12))
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(Color.accentColor.opacity(0.75))
                                .frame(width: max(2, geo.size.width * CGFloat(row.count) / CGFloat(maxCount)))
                        }
                    }
                    .frame(height: 8)
                    Text("\(row.count)")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .frame(width: 42, alignment: .trailing)
                }
            }
        }
    }
}

import SwiftUI

/// 侧边栏面板。命名避开 SwiftUI.Section，否则 tag 类型会解析错。
enum Panel: String, CaseIterable, Identifiable, Hashable {
    case overview
    case junk
    case large
    case duplicates
    case photos
    case launch

    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: return "总览"
        case .junk: return "可清理项"
        case .large: return "大文件"
        case .duplicates: return "重复文件"
        case .photos: return "照片图库"
        case .launch: return "启动项残留"
        }
    }
    var icon: String {
        switch self {
        case .overview: return "gauge.medium"
        case .junk: return "trash"
        case .large: return "doc.zipper"
        case .duplicates: return "doc.on.doc"
        case .photos: return "photo.on.rectangle.angled"
        case .launch: return "gearshape.2"
        }
    }
}

struct ContentView: View {
    @StateObject private var model = AppModel()
    @State private var panel: Panel = .overview

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(model: model, selection: $panel)
                .frame(width: 216)
            Divider()
            DetailView(panel: panel, model: model)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea(edges: .bottom)
        .task {
            if !model.hasScanned { await model.scanAll() }
        }
    }
}

struct Sidebar: View {
    @ObservedObject var model: AppModel
    @Binding var selection: Panel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 顶部留出交通灯空间
            Color.clear.frame(height: 38)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(Panel.allCases) { p in
                    row(p)
                }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 12)
            Divider().padding(.horizontal, 14)
            DiskBadge(stats: model.stats)
                .padding(14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial)
    }

    private func row(_ p: Panel) -> some View {
        let active = selection == p
        return Button {
            selection = p
        } label: {
            HStack(spacing: 9) {
                Image(systemName: p.icon)
                    .frame(width: 20, alignment: .center)
                    .foregroundStyle(active ? Color.accentColor : .secondary)
                Text(p.title)
                    .font(.system(size: 13, weight: active ? .semibold : .regular))
                    .foregroundStyle(Color.primary.opacity(active ? 1.0 : 0.82))
                Spacer(minLength: 4)
                if let badge = badge(p) {
                    Text(badge)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(active ? Color.accentColor.opacity(0.16) : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .help(p.title)
    }

    private func badge(_ p: Panel) -> String? {
        switch p {
        case .junk:
            let n = model.findings.count
            return n > 0 ? "\(n)" : nil
        case .large:
            let n = model.largeFiles.count
            return n > 0 ? "\(n)" : nil
        case .duplicates:
            let n = model.duplicates.count
            return n > 0 ? "\(n)" : nil
        case .launch:
            let n = model.orphans.count
            return n > 0 ? "\(n)" : nil
        case .overview, .photos:
            return nil
        }
    }
}

struct DiskBadge: View {
    let stats: DiskStats

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text("可用 \(stats.free.bytesDescription)")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                Spacer()
            }
            ProgressView(value: stats.usedFraction)
                .progressViewStyle(.linear)
                .tint(tint)
            Text("已用 \(stats.used.bytesDescription) / 共 \(stats.total.bytesDescription)")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }

    private var tint: Color {
        stats.usedFraction > 0.9 ? .red : stats.usedFraction > 0.78 ? .orange : .accentColor
    }
}

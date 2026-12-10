import SwiftUI

struct ContentView: View {
    @StateObject private var model = AppModel()
    @State private var selection: Section? = .overview

    enum Section: String, CaseIterable, Identifiable {
        case overview = "总览"
        case junk = "可清理项"
        case large = "大文件"
        case duplicates = "重复文件"
        case photos = "照片图库"
        case launch = "启动项残留"

        var id: String { rawValue }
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

    var body: some View {
        NavigationSplitView {
            List(Section.allCases, selection: $selection) { s in
                Label(s.rawValue, systemImage: s.icon).tag(s as Section?)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
            .safeAreaInset(edge: .bottom) {
                DiskBadge(stats: model.stats)
                    .padding(12)
            }
        } detail: {
            DetailView(section: selection ?? .overview, model: model)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await model.scanAll() }
                } label: {
                    Label("重新扫描", systemImage: "arrow.clockwise")
                }
                .disabled(model.isScanning)
            }
        }
    }
}

struct DiskBadge: View {
    let stats: DiskStats

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("可用 \(stats.free.bytesDescription)")
                    .font(.callout.weight(.medium))
                Spacer()
                Text("共 \(stats.total.bytesDescription)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: stats.usedFraction)
                .tint(stats.usedFraction > 0.9 ? .red : stats.usedFraction > 0.75 ? .orange : .accentColor)
        }
    }
}

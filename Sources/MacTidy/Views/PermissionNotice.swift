import SwiftUI
import AppKit

/// 隐私权限被拒时的提示卡片：说明原因、给出路径、提供一键重新申请。
struct PermissionNotice: View {
    let subject: String
    let reason: String
    let path: String
    let hint: String
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 15))
                    .foregroundStyle(.orange)
                Text("\(subject)：\(reason)")
                    .font(.system(size: 13, weight: .semibold))
            }
            Text(path)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .lineLimit(2)
            Text(hint)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                if let action {
                    Button("选择图库…", action: action)
                        .controlSize(.small)
                }
                Button("打开隐私设置") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.orange.opacity(0.35)))
    }
}

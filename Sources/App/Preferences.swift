import SwiftUI

struct Preferences: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var keys = ""
    @State private var allowUndo = true

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("设置").font(.system(size: 20, weight: .bold))
            VStack(alignment: .leading, spacing: 8) {
                Text("额外移除的 URL 参数").font(.headline)
                TextField("例如 ref, campaign_id", text: $keys).textFieldStyle(.roundedBorder)
                Text("用逗号或空格分隔，按完整参数名匹配，忽略大小写。带有常见签名参数的链接会被跳过。")
                    .foregroundStyle(Color.dim).font(.callout).fixedSize(horizontal: false, vertical: true)
                DisclosureGroup("内置参数") {
                    Text("utm_*、" + LinkFilter.keys.sorted().joined(separator: "、"))
                        .font(.callout).foregroundStyle(Color.dim).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 5)
                }.font(.callout)
            }
            Divider()
            Toggle("允许在 60 秒内撤销净化", isOn: $allowUndo)
            Text("只在内存中暂存上一次净化前的内容。再次复制、超时或退出后失效。开启自动净化后，系统可能会请求剪贴板访问权限。")
                .font(.callout).foregroundStyle(Color.dim).fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("ClipRinse 1.0.0").font(.caption).foregroundStyle(Color.dim)
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("完成") {
                    model.rules.extraKeys = keys.trimmingCharacters(in: .whitespacesAndNewlines)
                    model.allowUndo = allowUndo
                    dismiss()
                }.keyboardShortcut(.defaultAction)
            }.padding(.top, 5)
        }
        .onAppear { keys = model.rules.extraKeys; allowUndo = model.allowUndo }
        .padding(24).frame(width: 426)
        .foregroundStyle(Color.ink)
        .background(Color.canvas)
    }
}

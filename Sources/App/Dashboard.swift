import SwiftUI

struct Dashboard: View {
    @ObservedObject var model: AppModel
    let icon: NSImage
    @State private var sample = Self.example
    @FocusState private var editing: Bool
    @State private var showLineModes = false
    static let example = "分享一篇好文章\n\n\nhttps://example.com/read?id=42&utm_source=chat&spm=share"
    static let size = NSSize(width: 852, height: 602)

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.bottom, 19).padding(.top, 31)
            HStack(alignment: .top, spacing: 20) {
                controls.frame(width: 334)
                preview
            }
            .frame(height: 446)
            .padding(.horizontal, 26)
            Spacer(minLength: 0)
            footer
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Color.canvas)
        .foregroundStyle(Color.ink)
        .tint(Color.brand)
        .sheet(isPresented: $model.settingsShown) { Preferences(model: model) }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { note in
            if (note.object as? NSWindow)?.title == "ClipRinse" {
                sample = Self.example
                editing = false
            }
        }
    }

    private var header: some View {
        HStack(spacing: 0) {
            Image(nsImage: icon).resizable().frame(width: 58, height: 58).padding(.leading, -5)
            Text("ClipRinse").font(.system(size: 25, weight: .bold, design: .rounded))
                .padding(.leading, 8)
            Text("剪贴板净化器").font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.dim).padding(.leading, 12).padding(.top, 4)
            Spacer()
            Label("仅在本机处理", systemImage: "lock.shield")
                .font(.system(size: 12, weight: .medium)).foregroundStyle(Color.dim)
            Rectangle().fill(Color.hairline).frame(width: 1, height: 18).padding(.horizontal, 16)
            Button { model.settingsShown = true } label: {
                Image(systemName: "gearshape").font(.system(size: 17, weight: .medium))
                    .frame(width: 30, height: 30).contentShape(Rectangle())
            }.buttonStyle(.plain).help("设置").keyboardShortcut(",", modifiers: .command)
        }
        .frame(height: 48).padding(.horizontal, 26)
    }

    private var controls: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 9) {
                    Text("自动净化").font(.system(size: 21, weight: .bold))
                    HStack(spacing: 7) {
                        Circle().fill(model.automatic ? Color(0x94FFD5) : .white.opacity(0.8))
                            .frame(width: 7, height: 7)
                        Text(!model.rules.enabled ? "请先开启一条规则" :
                                (model.automatic ? "已开启，复制时自动处理" : "已暂停，仅手动处理"))
                            .font(.system(size: 12.5, weight: .medium))
                    }.foregroundStyle(.white.opacity(0.95))
                }
                Spacer()
                Toggle("自动净化", isOn: $model.automatic).toggleStyle(SwitchStyle(prominent: true)).accessibilityLabel("自动净化")
                    .disabled(!model.rules.enabled)
                    .help("开启后仅处理新复制的文本")
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20).frame(height: 102)
            .background(Watermark())
            .background(LinearGradient(colors: [Color(0x1559DE), Color(0x2977F9), Color(0x459FFA)],
                                       startPoint: .bottomLeading, endPoint: .topTrailing))
            .clipShape(RoundedRectangle(cornerRadius: 17))
            .shadow(color: Color.brandFill.opacity(0.12), radius: 7, y: 4)
            HStack {
                Text("净化规则").font(.system(size: 16, weight: .semibold))
                Spacer()
                Button("恢复默认") {
                    model.rules = Rules(extraKeys: model.rules.extraKeys)
                    model.show("已恢复默认规则，保留自定义参数")
                }
                .font(.system(size: 12)).foregroundStyle(Color.dim).buttonStyle(.plain)
                .help("恢复三条默认规则，保留自定义参数")
            }.frame(height: 22).padding(.top, 21).padding(.bottom, 11).padding(.horizontal, 2)
            VStack(spacing: 0) {
                rule("textformat", .brand, "去除富文本格式", isOn: $model.rules.plainText) {
                    Text(model.rules.plainText ? "仅保留纯文本内容" : "跳过含格式的内容")
                }
                ruleDivider
                rule("arrow.turn.down.left", .adaptive(0x0D9D87, 0x47D6C0), "整理多余换行",
                     isOn: Binding(get: { model.rules.lines != .off }, set: model.switchLines)) {
                    Button { showLineModes = true } label: {
                        HStack(spacing: 5) {
                            Text(model.rules.lines.title)
                            Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                        }
                    }.buttonStyle(.plain).fixedSize()
                        .popover(isPresented: $showLineModes, arrowEdge: .bottom) { lineModeChoices }
                }
                ruleDivider
                rule("link", .adaptive(0x8755DB, 0xB597FF), "移除追踪参数", isOn: $model.rules.cleanLinks) {
                    Text("utm_*、spm、fbclid 等")
                }
            }.panel()
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                Button { model.cleanNow() } label: {
                    Label("净化当前剪贴板", systemImage: "sparkles")
                }.buttonStyle(ActionStyle(primary: true))
                    .disabled(!model.rules.enabled)
                    .keyboardShortcut(.return, modifiers: .command)
                    .help("手动净化一次 (⌘↩)")
                Button { model.undo() } label: {
                    Label("撤销", systemImage: "arrow.uturn.backward")
                }.buttonStyle(ActionStyle()).frame(width: 102).disabled(!model.canUndo)
                    .help(model.allowUndo ? "在 60 秒内恢复本次净化前的内容" : "已在设置中关闭撤销")
            }
        }.frame(height: 446)
    }

    private var lineModeChoices: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(LineMode.allCases, id: \.rawValue) { mode in
                let selected = mode == model.rules.lines
                Button {
                    model.rules.lines = mode
                    showLineModes = false
                } label: {
                    HStack {
                        Text(mode.title)
                        Spacer()
                        if selected { Image(systemName: "checkmark") }
                    }
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.brand : Color.ink)
                    .padding(.horizontal, 10).frame(width: 172, height: 31)
                    .background(RoundedRectangle(cornerRadius: 7)
                        .fill(selected ? Color.brand.opacity(0.1) : .clear))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }.padding(7)
    }

    private var ruleDivider: some View {
        Rectangle().fill(Color.hairline).frame(height: 1).padding(.leading, 67)
    }

    private func rule<Subtitle: View>(_ symbol: String, _ color: Color, _ label: String,
                                     isOn: Binding<Bool>, @ViewBuilder subtitle: () -> Subtitle) -> some View {
        HStack(spacing: 13) {
            Group {
                if symbol == "textformat" { Text("Aa") }
                else { Image(systemName: symbol) }
            }.font(.system(size: 17, weight: .semibold))
                .foregroundStyle(color).frame(width: 37, height: 37)
                .background(RoundedRectangle(cornerRadius: 11).fill(color.opacity(0.11)))
            VStack(alignment: .leading, spacing: 5) {
                Text(label).font(.system(size: 14, weight: .semibold))
                subtitle().font(.system(size: 12)).foregroundStyle(Color.dim)
            }
            Spacer()
            Toggle(label, isOn: isOn).toggleStyle(SwitchStyle()).accessibilityLabel(label)
        }.padding(.horizontal, 17).frame(height: 76)
    }

    private var preview: some View {
        let result = TextCleaner.clean(sample, rules: model.rules)
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("实时预览").font(.system(size: 17, weight: .semibold))
                Spacer()
                Button {
                    editing = false
                    sample = Self.example
                } label: {
                    Label("载入示例", systemImage: "arrow.clockwise")
                }.buttonStyle(.plain).foregroundStyle(Color.brand).font(.system(size: 12, weight: .medium))
            }.frame(height: 24)
            HStack(spacing: 7) {
                Text("原文").fontWeight(.semibold)
                Text("可编辑").foregroundStyle(Color.dim)
                Spacer()
                Button("清空") { sample = ""; editing = true }
                    .buttonStyle(.plain).foregroundStyle(Color.dim).disabled(sample.isEmpty)
            }.font(.system(size: 12)).frame(height: 18).padding(.top, 17).padding(.bottom, 8)
            ZStack(alignment: .topLeading) {
                if sample.isEmpty {
                    Text("输入或粘贴文本，在下方查看结果").foregroundStyle(Color.dim)
                        .font(.system(size: 14)).padding(.leading, 5)
                }
                TextEditor(text: $sample)
                    .font(.system(size: 14, design: .monospaced))
                    .lineSpacing(4).scrollContentBackground(.hidden)
                    .focused($editing)
                    .disableAutocorrection(true)
            }
            .padding(.horizontal, 9).padding(.vertical, 12)
            .frame(height: 135)
            .background(Color.adaptive(0xF7F8FB, 0x1D2027))
            .clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(editing ? Color.brand : Color.hairline))
            HStack(spacing: 6) {
                Image(systemName: "sparkles").font(.system(size: 13, weight: .semibold))
                Text("净化结果").font(.system(size: 13, weight: .semibold))
                Spacer()
            }.foregroundStyle(Color.brand).frame(height: 19).padding(.top, 17).padding(.bottom, 8)
            ScrollView {
                Text(verbatim: result.text.isEmpty ? "等待输入…" : result.text)
                    .textSelection(.enabled)
                    .font(.system(size: 14, design: .monospaced)).lineSpacing(4)
                    .foregroundStyle(result.text.isEmpty ? Color.dim : Color.ink)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(.horizontal, 14).padding(.vertical, 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 11).fill(Color.brand.opacity(0.055)))
            .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Color.brand.opacity(0.15)))
            HStack(spacing: 5) {
                Text(details(result)).font(.system(size: 12)).foregroundStyle(Color.dim)
                Spacer(minLength: 0)
                Button { model.copy(result.text) } label: {
                    Label(model.copyConfirmed ? "已复制" : "复制结果",
                          systemImage: model.copyConfirmed ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 12.5, weight: .semibold))
                        .padding(.horizontal, 13).frame(height: 33)
                        .foregroundStyle(Color.brand)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color.brand.opacity(0.1)))
                }.buttonStyle(.plain).disabled(result.text.isEmpty)
            }.padding(.top, 15)
        }
        .padding(20).frame(maxWidth: .infinity, minHeight: 446, maxHeight: 446)
        .panel()
    }

    private func details(_ result: CleanResult) -> String {
        var parts: [String] = []
        if result.removedBreaks > 0 { parts.append("\(result.removedBreaks) 个换行") }
        if result.removedKeys > 0 { parts.append("\(result.removedKeys) 个追踪参数") }
        if parts.isEmpty { return sample.isEmpty ? "" : "无需调整文本" }
        return "已移除 " + parts.joined(separator: "、")
    }

    private var footer: some View {
        HStack(spacing: 7) {
            if model.notice.isEmpty {
                Image(systemName: "menubar.rectangle")
                Text("关闭窗口后，ClipRinse 会留在菜单栏")
            } else {
                Image(systemName: model.warning ? "exclamationmark.circle" : "checkmark.circle.fill")
                    .foregroundStyle(model.warning ? Color.orange : Color.green)
                Text(model.notice)
            }
            Spacer()
            Button("退出 ClipRinse") { NSApp.terminate(nil) }.buttonStyle(.plain)
            Text("⌘Q").font(.system(size: 11, weight: .medium))
        }.font(.system(size: 12)).foregroundStyle(Color.dim)
            .padding(.horizontal, 28).frame(height: 45)
            .overlay(alignment: .top) { Rectangle().fill(Color.hairline).frame(height: 1) }
    }
}

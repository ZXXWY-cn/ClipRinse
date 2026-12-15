import SwiftUI

extension LineMode {
    var title: String {
        switch self {
        case .off: return "不处理换行"
        case .compact: return "最多保留一个空行"
        case .tight: return "删除所有空行"
        case .single: return "合并为一行"
        }
    }
}

final class AppModel: ObservableObject {
    private let defaults: UserDefaults
    private let clipboard: Clipboard
    private var timer: Timer?
    private var lastLineMode: LineMode = .compact
    private var noticeUntil = Date.distantPast

    @Published var rules: Rules {
        didSet {
            if rules.lines != .off { lastLineMode = rules.lines }
            if !rules.enabled { automatic = false }
            save()
        }
    }
    @Published var automatic: Bool {
        didSet {
            if automatic { clipboard.startWatching() }
            notice = ""
            defaults.set(automatic, forKey: "automatic")
        }
    }
    @Published var allowUndo: Bool {
        didSet {
            defaults.set(allowUndo, forKey: "allowUndo")
            clipboard.allowUndo = allowUndo
            canUndo = clipboard.canUndo
        }
    }
    @Published private(set) var canUndo = false
    @Published private(set) var notice = ""
    @Published private(set) var warning = false
    @Published private(set) var copyConfirmed = false
    @Published var settingsShown = false

    init(board: NSPasteboard, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.clipboard = Clipboard(board)
        defaults.register(defaults: ["plainText": true, "cleanLinks": true, "allowUndo": true])
        let lineMode = defaults.string(forKey: "lineMode").flatMap(LineMode.init(rawValue:)) ?? .compact
        self.lastLineMode = defaults.string(forKey: "lastLineMode").flatMap(LineMode.init(rawValue:)) ?? .compact
        let stored = Rules(plainText: defaults.bool(forKey: "plainText"), lines: lineMode,
                           cleanLinks: defaults.bool(forKey: "cleanLinks"),
                           extraKeys: defaults.string(forKey: "extraKeys") ?? "")
        self.rules = stored
        self.automatic = stored.enabled && defaults.bool(forKey: "automatic")
        let undo = defaults.bool(forKey: "allowUndo")
        self.allowUndo = undo
        self.clipboard.allowUndo = undo
    }

    func start() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in self?.tick() }
        timer.tolerance = 0.04
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func save() {
        defaults.set(rules.plainText, forKey: "plainText")
        defaults.set(rules.lines.rawValue, forKey: "lineMode")
        defaults.set(lastLineMode.rawValue, forKey: "lastLineMode")
        defaults.set(rules.cleanLinks, forKey: "cleanLinks")
        defaults.set(rules.extraKeys, forKey: "extraKeys")
    }

    func tick() {
        if !notice.isEmpty && Date() > noticeUntil { notice = "" }
        if automatic, let event = clipboard.poll(rules) {
            handle(event, manual: false)
        }
        if canUndo && !clipboard.canUndo { canUndo = false }
    }

    func switchLines(_ on: Bool) {
        rules.lines = on ? lastLineMode : .off
    }

    func cleanNow() { handle(clipboard.clean(rules), manual: true) }
    func undo() { handle(clipboard.undo(), manual: true) }

    func copy(_ text: String) {
        if clipboard.copyPreview(text) {
            canUndo = false
            copyConfirmed = true
            show("已复制预览结果")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
                self?.copyConfirmed = false
            }
        } else {
            show("写入剪贴板失败，请重试", warning: true)
        }
    }

    func show(_ text: String, warning: Bool = false) {
        self.warning = warning
        notice = text
        noticeUntil = Date().addingTimeInterval(warning ? 10 : 5)
    }

    private func handle(_ event: Clipboard.Event, manual: Bool) {
        canUndo = clipboard.canUndo
        switch event {
        case let .cleaned(format, breaks, keys):
            var summary: [String] = []
            if format { summary.append("已转为纯文本") }
            if breaks > 0 { summary.append("移除 \(breaks) 个换行") }
            if keys > 0 { summary.append("移除 \(keys) 个追踪参数") }
            show(summary.joined(separator: " · "))
        case .unchanged:
            if manual { show("当前文本无需净化") }
        case .skipped:
            if manual { show("已跳过，请复制一段可处理的文本", warning: true) }
        case .tooLarge: show("已跳过，文本或附带格式过大", warning: true)
        case .changedDuringRead: show("剪贴板已更新，已取消本次写入")
        case .denied:
            automatic = false
            show("请在系统设置中允许 ClipRinse 访问剪贴板", warning: true)
        case .failed: show("无法写入剪贴板，请重试", warning: true)
        case .expired: show("原内容已过期或剪贴板已更新", warning: true)
        case .restored: show("已恢复净化前的剪贴板内容")
        }
    }
}

import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var status: NSStatusItem!
    private var window: NSWindow!
    private var model: AppModel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        model = AppModel(board: .general)
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        menuNeedsUpdate(menu)
        status.menu = menu
        if let button = status.button {
            let image = NSImage(systemSymbolName: "clipboard", accessibilityDescription: "ClipRinse")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "ClipRinse · 剪贴板净化器"
        }
        installKeyCommands()
        let rect = NSRect(origin: .zero, size: Dashboard.size)
        window = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.title = "ClipRinse"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.isRestorable = false
        let content = Dashboard(model: model, icon: NSApp.applicationIconImage)
        let host = NSHostingView(rootView: content.ignoresSafeArea())
        host.sizingOptions = []
        window.contentView = host
        window.setFrame(rect, display: false)
        window.center()
        model.start()
        openWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if window != nil { openWindow() }
        return true
    }

    @objc private func openWindow() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func toggleAutomatic() { model.automatic.toggle() }
    @objc private func cleanNow() { model.cleanNow() }
    @objc private func undo() { model.undo() }
    @objc private func openPreferences() { openWindow(); model.settingsShown = true }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func entry(_ title: String, _ symbol: String, _ action: Selector, enabled: Bool = true) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            item.isEnabled = enabled
            item.target = self
        }
        let heading = menu.addItem(withTitle: model.automatic ? "ClipRinse · 自动净化中" : "ClipRinse · 已暂停",
                                   action: nil, keyEquivalent: "")
        heading.isEnabled = false
        if !model.notice.isEmpty {
            menu.addItem(withTitle: model.notice, action: nil, keyEquivalent: "").isEnabled = false
        }
        menu.addItem(.separator())
        entry(model.automatic ? "暂停自动净化" : "开启自动净化", model.automatic ? "pause.circle" : "play.circle",
              #selector(toggleAutomatic), enabled: model.rules.enabled)
        entry("净化当前剪贴板", "sparkles", #selector(cleanNow), enabled: model.rules.enabled)
        entry("撤销上次净化", "arrow.uturn.backward", #selector(undo), enabled: model.canUndo)
        menu.addItem(.separator())
        entry("打开 ClipRinse", "macwindow", #selector(openWindow))
        entry("设置…", "gearshape", #selector(openPreferences))
        menu.addItem(.separator())
        let quit = menu.addItem(withTitle: "退出 ClipRinse", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
    }

    private func installKeyCommands() {
        let menu = NSMenu()
        let appMenu = NSMenu()
        menu.addItem(withTitle: "ClipRinse", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(withTitle: "退出 ClipRinse", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "编辑")
        menu.addItem(withTitle: "编辑", action: nil, keyEquivalent: "").submenu = edit
        for (text, selector, key) in [("撤销", "undo:", "z"), ("重做", "redo:", "Z"), ("剪切", "cut:", "x"),
                                      ("复制", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")] {
            edit.addItem(withTitle: text, action: NSSelectorFromString(selector), keyEquivalent: key)
        }
        NSApp.mainMenu = menu
    }
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.setActivationPolicy(.accessory)
application.delegate = delegate
application.run()

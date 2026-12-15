import AppKit
import SwiftUI

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let board = NSPasteboard.withUniqueName()
defer { board.releaseGlobally() }
let id = "cliprinse.preview.\(UUID().uuidString)"
let defaults = UserDefaults(suiteName: id)!
defer { defaults.removePersistentDomain(forName: id) }
let model = AppModel(board: board, defaults: defaults)
let icon = NSImage(contentsOfFile: "Resources/ClipRinse.icns")!

// Exercise the same controller used by the real menu and window.
precondition(!model.automatic)
let raw = "https://example.org/?spm=3"
board.clearContents()
board.setString(raw, forType: .string)
model.automatic = true
model.tick()
precondition(board.string(forType: .string) == raw)
board.clearContents()
board.setString(raw, forType: .string)
model.tick()
precondition(model.canUndo && board.string(forType: .string) == "https://example.org/")
model.undo()
model.tick()
precondition(!model.canUndo && board.string(forType: .string) == raw)
model.automatic = false
model.allowUndo = false
model.cleanNow()
precondition(!model.canUndo && board.string(forType: .string) == "https://example.org/")
model.rules.lines = .single
model.switchLines(false)
model.switchLines(true)
precondition(model.rules.lines == .single)
model.rules = Rules()
model.allowUndo = true
model.automatic = true
precondition(AppModel(board: board, defaults: defaults).automatic)
print("✓ App controller and preference round trip")

func capture(_ name: String, _ appearance: NSAppearance.Name) throws {
    let rect = NSRect(origin: .zero, size: Dashboard.size)
    let window = NSWindow(contentRect: rect, styleMask: [.borderless], backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: appearance)
    window.isReleasedWhenClosed = false
    let hosting = NSHostingView(rootView: Dashboard(model: model, icon: icon))
    window.contentView = hosting
    window.setContentSize(rect.size)
    window.makeFirstResponder(nil)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.45))
    hosting.layoutSubtreeIfNeeded()
    hosting.displayIfNeeded()
    let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds)!
    hosting.cacheDisplay(in: hosting.bounds, to: rep)
    let url = URL(fileURLWithPath: "Docs/\(name).png")
    try rep.representation(using: .png, properties: [:])!.write(to: url)
    window.close()
    print("✓ \(url.lastPathComponent) (\(rep.pixelsWide) × \(rep.pixelsHigh))")
}
try capture("light", .aqua)
try capture("dark", .darkAqua)

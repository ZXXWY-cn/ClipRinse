// Rebuild the original vector artwork and all macOS icon sizes with `make icon`.
import AppKit

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func drawIcon() {
    func block(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: radius, yRadius: radius)
    }
    func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> NSBezierPath {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: x, y: y + r))
        for (a, b): (CGFloat, CGFloat) in [(1, 0), (0, -1), (-1, 0), (0, 1)] {
            p.curve(to: NSPoint(x: x + a*r, y: y + b*r),
                    controlPoint1: NSPoint(x: x - b*r*0.30, y: y + a*r*0.30),
                    controlPoint2: NSPoint(x: x + a*r*0.30, y: y + b*r*0.30))
        }
        return p
    }
    let tile = block(92, 92, 840, 840, 194)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x0C2458).withAlphaComponent(0.28)
    shadow.shadowOffset = NSSize(width: 0, height: -18 * NSGraphicsContext.current!.cgContext.ctm.a)
    shadow.shadowBlurRadius = 32 * NSGraphicsContext.current!.cgContext.ctm.a
    shadow.set()
    color(0x1861ED).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [color(0x4CC6FF), color(0x247BFC), color(0x2145D9)])!.draw(in: tile, angle: -60)
    NSColor.white.withAlphaComponent(0.26).setStroke()
    tile.lineWidth = 5
    tile.stroke()

    let paper = block(285, 245, 414, 492, 72)
    NSGraphicsContext.saveGraphicsState()
    shadow.shadowColor = color(0x002FB6).withAlphaComponent(0.27)
    shadow.shadowBlurRadius = 20 * NSGraphicsContext.current!.cgContext.ctm.a
    shadow.shadowOffset = NSSize(width: 0, height: -12 * NSGraphicsContext.current!.cgContext.ctm.a)
    shadow.set()
    NSColor.white.setFill()
    paper.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [.white, color(0xDBF5FF)])!.draw(in: paper, angle: -90)
    color(0x287DFB).setFill()
    block(368, 648, 248, 114, 52).fill()
    NSGradient(colors: [.white, color(0x9CF5FF)])!.draw(in: block(395, 675, 194, 102, 48), angle: -90)
    color(0x3983FA).setFill()
    block(358, 531, 253, 40, 20).fill()
    block(358, 440, 148, 40, 20).fill()
    let shine = star(665, 360, 169)
    color(0x2562ED).setStroke()
    shine.lineWidth = 50
    shine.lineJoinStyle = .round
    shine.stroke()
    NSColor.white.setFill()
    shine.fill()
    color(0x91FCFF).setFill()
    star(786, 552, 65).fill()
}

let folder = ".build/ClipRinse.iconset"
try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in 1...2 {
        let n = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n,
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let factor = CGFloat(n) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
        drawIcon()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let url = URL(fileURLWithPath: "\(folder)/icon_\(size)x\(size)\(suffix).png")
        try bitmap.representation(using: .png, properties: [:])!.write(to: url)
    }
}

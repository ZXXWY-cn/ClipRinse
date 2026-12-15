import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(.sRGB, red: Double(rgb >> 16) / 255,
                  green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }

    static func adaptive(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16) / 255,
                           green: CGFloat((hex >> 8) & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }

    static let canvas = adaptive(0xF5F7FB, 0x191B21)
    static let card = adaptive(0xFFFFFF, 0x252830)
    static let ink = adaptive(0x16223B, 0xF6F7FD)
    static let dim = adaptive(0x66738A, 0xACB7CB)
    static let hairline = adaptive(0xE5E9F2, 0x383D48)
    static let brand = adaptive(0x2166EB, 0x73A9FF)
    static let brandFill = Color(0x2166EB)
}

extension View {
    func panel(radius: CGFloat = 16) -> some View {
        background(RoundedRectangle(cornerRadius: radius).fill(Color.card))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Color.hairline))
            .shadow(color: Color(0x1C3152).opacity(0.035), radius: 5, y: 2)
    }
}

struct ActionStyle: ButtonStyle {
    var primary = false
    var height: CGFloat = 40
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(primary ? .white : Color.ink)
            .background(RoundedRectangle(cornerRadius: 10).fill(primary ? Color.brandFill : Color.card))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(primary ? .clear : Color.hairline))
            .brightness(configuration.isPressed ? -0.06 : 0)
            .opacity(enabled ? 1 : 0.46)
            .contentShape(Rectangle())
    }
}

struct SwitchStyle: ToggleStyle {
    var prominent = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule()
                .fill(track(configuration.isOn))
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle().fill(prominent && configuration.isOn ? Color.brandFill : Color.white)
                        .shadow(color: .black.opacity(0.13), radius: 1.5, y: 1)
                        .padding(3)
                }
                .frame(width: prominent ? 46 : 37, height: prominent ? 27 : 22)
                .animation(.easeOut(duration: 0.14), value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityValue(configuration.isOn ? "已开启" : "已关闭")
    }
    private func track(_ on: Bool) -> Color {
        if prominent { return on ? .white : .white.opacity(0.34) }
        return on ? .brandFill : Color.adaptive(0xCFD6E2, 0x535A69)
    }
}

struct Watermark: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            for i in 0...15 {
                let shift = CGFloat(i) * 3.7
                var wave = Path()
                wave.move(to: CGPoint(x: w * 0.12, y: h + shift + 8))
                wave.addCurve(to: CGPoint(x: w + 10, y: 4 + 1.75 * shift),
                              control1: CGPoint(x: w * 0.61, y: h * 1.42 - shift),
                              control2: CGPoint(x: w * 0.64, y: -0.58 * h + 2.6 * shift))
                context.stroke(wave, with: .color(.white.opacity(0.17)), lineWidth: 0.9)
            }
            for (x, y, r): (CGFloat, CGFloat, CGFloat) in [(0.62, 0.28, 4), (0.72, 0.15, 2), (0.54, 0.54, 2.6)] {
                let rect = CGRect(x: x * w - r, y: y * h - r, width: 2 * r, height: 2 * r)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.42)))
            }
        }
        .allowsHitTesting(false)
    }
}

import SwiftUI
import UIKit

extension Color {
    init(light: UInt32, dark: UInt32) {
        self = Color(UIColor { t in
            let v = t.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
                           blue: CGFloat(v & 0xff) / 255, alpha: 1)
        })
    }
}

/// Paper, ink and one seal color. Nothing else.
enum Ink {
    static let paper = Color(light: 0xF3EEE4, dark: 0x13120F)
    static let sheet = Color(light: 0xFBF8F2, dark: 0x1C1A16)
    static let ink = Color(light: 0x1D1B17, dark: 0xECE5D8)
    static let faded = Color(light: 0x8C857A, dark: 0x8A8377)
    static let ghost = Color(light: 0xB9B2A6, dark: 0x59544B)
    static let rule = Color(light: 0xDCD4C6, dark: 0x2E2B25)
    static let seal = Color(light: 0xA2342B, dark: 0xD0584C)
    static let sealSoft = Color(light: 0xF1DFD8, dark: 0x3A1F1B)
}

enum Typo {
    static func serif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: .serif) }
    static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }
}

enum Haptic {
    static func tap() { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7) }
    static func stamp() { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 1) }
    static func seal() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func tick() { UISelectionFeedbackGenerator().selectionChanged() }
}

/// Fine paper grain drawn once, so surfaces are not flat digital fills.
struct Grain: View {
    var body: some View {
        Canvas { ctx, size in
            var rng = SeededRandom(seed: 7)
            let count = Int(size.width * size.height / 90)
            for _ in 0..<count {
                let x = rng.next() * size.width, y = rng.next() * size.height
                let a = 0.018 + rng.next() * 0.03
                ctx.fill(Path(CGRect(x: x, y: y, width: 1, height: 1)), with: .color(Ink.ink.opacity(a)))
            }
        }
        .allowsHitTesting(false)
        .drawingGroup()
    }
}

struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1 }
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((state >> 33) % 10_000) / 10_000
    }
}

struct PaperBackground: View {
    var body: some View {
        ZStack { Ink.paper; Grain() }.ignoresSafeArea()
    }
}

extension View {
    func pressable(scale: CGFloat = 0.97) -> some View { buttonStyle(Press(scale: scale)) }
}

struct Press: ButtonStyle {
    var scale: CGFloat
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

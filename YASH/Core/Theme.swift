import SwiftUI

extension Color {
    /// Blend towards another colour (0 = self, 1 = other).
    func mixed(with other: Color, _ t: Double) -> Color {
        var a: (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0), b: (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        UIColor(self).getRed(&a.0, green: &a.1, blue: &a.2, alpha: &a.3); UIColor(other).getRed(&b.0, green: &b.1, blue: &b.2, alpha: &b.3)
        let k = CGFloat(t)
        return Color(.sRGB, red: Double(a.0 + (b.0 - a.0) * k), green: Double(a.1 + (b.1 - a.1) * k), blue: Double(a.2 + (b.2 - a.2) * k), opacity: 1)
    }
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

/// The app's main colour. White reads well on each of these; everything else is derived from the base.
struct Palette { let name: String; let base: UInt32; let iconName: String? }
enum Palettes {
    static let all: [Palette] = [
        Palette(name: "Red", base: 0xC14333, iconName: nil),
        Palette(name: "Purple", base: 0x6F46B5, iconName: "AppIcon-Purple"),
        Palette(name: "Blue", base: 0x2E63C4, iconName: "AppIcon-Blue"),
        Palette(name: "Teal", base: 0x1E7A78, iconName: "AppIcon-Teal"),
        Palette(name: "Green", base: 0x2F7D4E, iconName: "AppIcon-Green"),
        Palette(name: "Orange", base: 0xC25A1B, iconName: "AppIcon-Orange"),
        Palette(name: "Pink", base: 0xB23B6F, iconName: "AppIcon-Pink"),
    ]
    static let key = "yash.palette"
    static var index: Int { let i = UserDefaults.standard.integer(forKey: key); return all.indices.contains(i) ? i : 0 }
    static var current: Palette { all[index] }

    /// Next colour; also switches the home-screen icon to match (iOS shows its own small confirmation).
    static func cycle() { set((index + 1) % all.count) }

    /// Off: the home-screen icon stays one fixed look, so iOS never shows its "You have changed the icon" pop-up.
    /// (The alternate icons are still in the app; set this to true to bring icon-following back.)
    static let changesAppIcon = false

    static func set(_ n: Int) {
        guard all.indices.contains(n) else { return }
        UserDefaults.standard.set(n, forKey: key)
        guard changesAppIcon else { return }
        let icon = all[n].iconName
        DispatchQueue.main.async {
            guard UIApplication.shared.supportsAlternateIcons, UIApplication.shared.alternateIconName != icon else { return }
            UIApplication.shared.setAlternateIconName(icon) { _ in }
        }
    }

    /// One-time tidy: if an earlier version left a coloured icon on the home screen, go back to the main one.
    static func settleIcon() {
        guard !changesAppIcon, UIApplication.shared.alternateIconName != nil else { return }
        UIApplication.shared.setAlternateIconName(nil) { _ in }
    }
}

enum Theme {
    static var red: Color { Color(hex: Palettes.current.base) }        // the main colour (opening screen, background)
    // The whole app is red and white: red ground, white ink, darker-red cards, white buttons with red text.
    static let coral = Color.white               // primary accent (buttons, selected states)
    static var onAccent: Color { red }           // text/icons that sit on an accent fill
    static var bg: Color { red }
    /// A darker shade of the main colour, for switches and the like.
    static var deep: Color { Color(hex: Palettes.current.base).mixed(with: .black, 0.45) }
    static let card = Color.black.opacity(0.24)
    static let ink = Color.white
    static let sub = Color.white.opacity(0.74)
    static let empty = Color.white.opacity(0.16) // unfilled heat-map square
    /// One colour per habit, picked in the editor.
    static let palette: [Color] = [.white]
    /// Each habit gets its own soft colour for its little squares, so they are easy to tell apart on any main colour.
    static let pastels: [Color] = [0xFFD166, 0xA5D8FF, 0xB8F2C9, 0xFFB5C8, 0xD7B8FF, 0xFFC9A0, 0x9AE6E0, 0xE6F59A].map { Color(hex: $0) }
    /// A deeper, saturated partner for each pastel, so an icon reads clearly on a solid white tile.
    static let iconTones: [Color] = [0xE09A00, 0x2F7FE0, 0x1C9E52, 0xE0457A, 0x8A4DE0, 0xE0702A, 0x0E9C95, 0x7E9A00].map { Color(hex: $0) }
    static func iconTone(_ i: Int) -> Color { iconTones[((i % iconTones.count) + iconTones.count) % iconTones.count] }
    static func pastel(_ i: Int) -> Color { pastels[((i % pastels.count) + pastels.count) % pastels.count] }
    static func accent(_ i: Int) -> Color { palette[((i % palette.count) + palette.count) % palette.count] }

    /// App font: Avenir Next (clean, slightly geometric). Weights map onto its own cuts.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        let name: String
        switch weight {
        case .heavy, .black: name = "AvenirNext-Heavy"
        case .bold: name = "AvenirNext-Bold"
        case .semibold: name = "AvenirNext-DemiBold"
        case .medium: name = "AvenirNext-Medium"
        default: name = "AvenirNext-Regular"
        }
        return .custom(name, size: size)
    }
}

/// Colours for a screen area. Good habits are light and friendly; bad habits turn the interface red.
struct Skin {
    var card: Color, ink: Color, sub: Color, empty: Color, outline: Color
    var tint: Color?            // overrides the habit colour (bad habits are drawn in white on red)
    var onTint: Color
    /// The same skin with a dark tick, for the soft per-habit squares.
    var softTick: Skin { var s = self; s.onTint = Color.black.opacity(0.62); return s }
    static var light: Skin { .red }
    static var red: Skin { Skin(card: Color.black.opacity(0.24), ink: .white, sub: .white.opacity(0.74), empty: Color.white.opacity(0.16), outline: .white, tint: .white, onTint: Theme.red) }
    static func of(_ kind: HabitKind) -> Skin { .red }
}

enum Haptic {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func done() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    private static let keyGen = UIImpactFeedbackGenerator(style: .rigid)
    /// A crisp tick for each typed character (the "tuck tuck" of a keyboard).
    static func key(strong: Bool = false) { keyGen.impactOccurred(intensity: strong ? 0.9 : 0.55); keyGen.prepare() }
    static func press() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
}

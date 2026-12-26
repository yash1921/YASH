import SwiftUI

/// Minimal white line-style icons instead of emoji. A habit stores the SF Symbol name (older habits stored an emoji, mapped here).
enum HabitIconSet {
    static let symbols = ["hair.routine", "scissors", "drop.fill", "figure.run", "book.fill", "figure.mind.and.body", "bed.double.fill",
                          "leaf.fill", "dumbbell.fill", "nosign", "iphone.slash", "birthday.cake.fill", "sun.max.fill",
                          "heart.fill", "moon.stars.fill", "pencil", "fork.knife", "flame.fill", "figure.flexibility"]
    private static let fromEmoji: [String: String] = [
        "💇": "hair.routine", "💧": "drop.fill", "🏃": "figure.run", "📚": "book.fill", "🧘": "figure.mind.and.body", "😴": "bed.double.fill",
        "🥗": "leaf.fill", "🏋️": "dumbbell.fill", "🏋": "dumbbell.fill", "🚭": "nosign", "📵": "iphone.slash", "🍬": "birthday.cake.fill",
        "☀️": "sun.max.fill", "☀": "sun.max.fill", "🤸": "figure.flexibility", "🌅": "sun.max.fill", "✨": "sparkles",
    ]
    /// Picks a fitting icon from what the habit is called ("Hair care routine" → hair, "Read 10 pages" → book...).
    static func suggest(for name: String) -> String? {
        let n = name.lowercased()
        let rules: [(String, [String])] = [
            ("hair.routine", ["hair", "scalp", "shampoo"]),
            ("drop.fill", ["water", "drink", "hydrat"]),
            ("figure.run", ["run", "jog", "walk", "cardio", "steps"]),
            ("dumbbell.fill", ["gym", "workout", "lift", "weights", "exercise"]),
            ("figure.flexibility", ["stretch", "yoga", "mobility"]),
            ("figure.mind.and.body", ["meditat", "mindful", "breath"]),
            ("book.fill", ["read", "book", "study", "learn"]),
            ("pencil", ["journal", "write", "diary", "note"]),
            ("bed.double.fill", ["sleep", "bed", "nap"]),
            ("sun.max.fill", ["wake", "morning", "sun"]),
            ("moon.stars.fill", ["night", "evening"]),
            ("leaf.fill", ["salad", "diet", "vegetable", "fruit", "healthy"]),
            ("fork.knife", ["eat", "meal", "breakfast", "lunch", "dinner", "cook"]),
            ("iphone.slash", ["phone", "scroll", "social", "instagram", "screen"]),
            ("birthday.cake.fill", ["sugar", "sweet", "junk", "dessert"]),
            ("nosign", ["smok", "vape", "alcohol", "quit"]),
        ]
        return rules.first { r in r.1.contains { n.contains($0) } }?.0
    }

    /// The habit name that goes with an icon, so picking "meditation" fills in "Meditation".
    static func title(for symbol: String) -> String? {
        [
            "hair.routine": "Hair care", "scissors": "Haircut", "drop.fill": "Drink water", "figure.run": "Run",
            "book.fill": "Read", "figure.mind.and.body": "Meditation", "bed.double.fill": "Sleep early", "leaf.fill": "Eat healthy",
            "dumbbell.fill": "Workout", "nosign": "Quit a bad habit", "iphone.slash": "Less phone time", "birthday.cake.fill": "No sugar",
            "sun.max.fill": "Wake up early", "heart.fill": "Self care", "moon.stars.fill": "Night routine", "pencil": "Journal",
            "fork.knife": "Eat on time", "flame.fill": "Burn calories", "figure.flexibility": "Stretch",
        ][symbol]
    }

    static func symbol(for stored: String) -> String {
        if stored.range(of: "^[a-z0-9.]+$", options: .regularExpression) != nil { return stored }
        return fromEmoji[stored] ?? "sparkles"
    }
}

struct HabitIcon: View {
    let stored: String
    var size: CGFloat = 20
    var color: Color = .white
    var body: some View {
        let name = HabitIconSet.symbol(for: stored)
        if name == "hair.routine" {
            HairRoutineGlyph().stroke(color, style: StrokeStyle(lineWidth: max(1.6, size * 0.085), lineCap: .round, lineJoin: .round))
                .frame(width: size * 1.1, height: size * 1.1)
        } else {
            Image(systemName: name).font(.system(size: size, weight: .semibold)).foregroundStyle(color)
        }
    }
}

/// Three flowing strands of hair inside a circular "repeat" arrow: hair + routine.
struct HairRoutineGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let u = min(rect.width, rect.height) / 24
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * u, y: rect.minY + y * u) }
        var p = Path()
        // routine: an open circle with an arrowhead
        p.addArc(center: pt(12, 12), radius: 10.5 * u, startAngle: .degrees(-50), endAngle: .degrees(235), clockwise: false)
        let tip = pt(12 + 10.5 * cos(-50 * .pi / 180), 12 + 10.5 * sin(-50 * .pi / 180))
        p.move(to: CGPoint(x: tip.x - 3.4 * u, y: tip.y - 0.6 * u)); p.addLine(to: tip); p.addLine(to: CGPoint(x: tip.x - 0.4 * u, y: tip.y + 3.6 * u))
        // hair: three wavy strands
        for (i, x) in [8.2, 12.0, 15.8].enumerated() {
            let top: CGFloat = i == 1 ? 5.2 : 6.4
            p.move(to: pt(x, top))
            p.addCurve(to: pt(x, 17.8), control1: pt(x + 2.6, top + 3.6), control2: pt(x - 2.6, top + 8.0))
        }
        return p
    }
}

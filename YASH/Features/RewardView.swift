import SwiftUI

/// The "well done" screen after a care session: a glowing badge, falling confetti, your streak and this week.
struct RewardView: View {
    var kind: CareKind
    var onDone: () -> Void

    @State private var appeared = false
    private let streak: Int
    private let total: Int
    private let week: [(day: Date, done: Bool)]

    init(kind: CareKind, onDone: @escaping () -> Void) {
        self.kind = kind; self.onDone = onDone
        streak = CareLog.streak(kind); total = CareLog.total(kind); week = CareLog.week(kind)
    }

    private var line: String {
        switch streak {
        case 0, 1: return "Day one done. The best streaks start like this."
        case 2...6: return "\(streak) days in a row. Keep it going, Yash."
        case 7...29: return "\(streak) days straight. This is a habit now."
        default: return "\(streak) days. That is real discipline."
        }
    }

    var body: some View {
        ZStack {
            Theme.red.ignoresSafeArea()
            RadialGradient(colors: [Color(hex: 0xFFD84D).opacity(0.30), .clear], center: .init(x: 0.5, y: 0.3), startRadius: 10, endRadius: 380).ignoresSafeArea()
            Confetti().ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 18) {
                Spacer(minLength: 20)
                badge
                VStack(spacing: 6) {
                    Text(kind.done).font(Theme.font(36, .heavy)).foregroundStyle(.white)
                    Text(line).font(Theme.font(17, .medium)).foregroundStyle(.white.opacity(0.9)).multilineTextAlignment(.center)
                }
                .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 14)
                HStack(spacing: 10) {
                    stat("flame.fill", "\(streak)", streak == 1 ? "day streak" : "day streak", flame: true)
                    stat("checkmark.seal.fill", "\(total)", total == 1 ? "session" : "sessions", flame: false)
                    stat("clock.fill", "\(kind.minutes)", "minutes", flame: false)
                }
                weekRow
                Spacer(minLength: 0)
                Button { Haptic.tap(); onDone() } label: {
                    Text("Continue").font(Theme.font(18, .heavy)).foregroundStyle(Theme.onAccent).frame(maxWidth: .infinity).frame(height: 54).background(Color.white, in: Capsule())
                }.buttonStyle(.plain)
            }
            .padding(.horizontal, 22).padding(.bottom, 16)
        }
        .preferredColorScheme(.dark)
        .onAppear { Haptic.done(); withAnimation(.spring(response: 0.7, dampingFraction: 0.6)) { appeared = true } }
    }

    private var badge: some View {
        ZStack {
            TimelineView(.animation) { ctx in
                let a = ctx.date.timeIntervalSinceReferenceDate * 18
                AngularGradient(colors: (0..<12).flatMap { _ in [Color.white.opacity(0.0), Color(hex: 0xFFD84D).opacity(0.35)] } + [Color.white.opacity(0.0)],
                                center: .center, angle: .degrees(a))
                    .mask(Circle()).frame(width: 260, height: 260).blur(radius: 2)
            }
            Circle().fill(.white.opacity(0.18)).frame(width: 190, height: 190)
            Circle().fill(.white).frame(width: 150, height: 150).shadow(color: Color(hex: 0xFFD84D).opacity(0.7), radius: 24)
            Image(systemName: kind.symbol).font(.system(size: 62, weight: .semibold)).foregroundStyle(Theme.red)
            Image(systemName: "sparkles").font(.system(size: 30)).foregroundStyle(Color(hex: 0xFFD84D)).offset(x: 62, y: -62)
        }
        .scaleEffect(appeared ? 1 : 0.2).opacity(appeared ? 1 : 0)
        .frame(height: 230)
    }

    private func stat(_ icon: String, _ value: String, _ label: String, flame: Bool) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 18, weight: .bold))
                .foregroundStyle(flame ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFD84D), Color(hex: 0xFF8A1F)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white))
            Text(value).font(Theme.font(28, .heavy)).foregroundStyle(.white)
            Text(label).font(Theme.font(12, .bold)).foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12).background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var weekRow: some View {
        VStack(spacing: 8) {
            Text("THIS WEEK").font(Theme.font(11, .heavy)).tracking(1.4).foregroundStyle(.white.opacity(0.75))
            HStack(spacing: 10) {
                ForEach(Array(week.enumerated()), id: \.offset) { _, d in
                    VStack(spacing: 5) {
                        Circle().fill(d.done ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFE680), Color(hex: 0xFFB020)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white.opacity(0.18)))
                            .frame(width: 30, height: 30)
                            .overlay { if d.done { Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundStyle(Theme.red) } }
                            .shadow(color: d.done ? Color(hex: 0xFFD84D).opacity(0.6) : .clear, radius: 5)
                        Text(d.day.formatted(.dateTime.weekday(.narrow))).font(Theme.font(11, .bold)).foregroundStyle(.white.opacity(0.75))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 14).background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Confetti that keeps drifting down for a few seconds, drawn from the clock so it needs no state.
private struct Confetti: View {
    private let colors: [Color] = [Color(hex: 0xFFD84D), .white, Color(hex: 0xFF8A1F), Color(hex: 0xFFB070), Color(hex: 0xFFE680)]
    @State private var start = Date()
    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSince(start)
            GeometryReader { g in
                ForEach(0..<46, id: \.self) { i in
                    let r = rnd(i)
                    let delay = r.0 * 1.6
                    let life = 3.2 + r.1 * 2.0
                    let u = (t - delay) / life
                    if u > 0 && u < 1 {
                        RoundedRectangle(cornerRadius: 2).fill(colors[i % colors.count])
                            .frame(width: 6 + r.2 * 6, height: 10 + r.2 * 8)
                            .rotationEffect(.degrees(r.1 * 360 + t * (120 + r.0 * 200)))
                            .rotation3DEffect(.degrees(t * 220 * (r.2 + 0.3)), axis: (x: 1, y: 0.4, z: 0))
                            .position(x: g.size.width * r.2 + sin(t * 2 + r.0 * 6) * 22, y: -20 + (g.size.height + 40) * u)
                            .opacity(u > 0.85 ? (1 - u) / 0.15 : 1)
                    }
                }
            }
        }
    }
    private func rnd(_ i: Int) -> (Double, Double, Double) {
        func h(_ n: Int) -> Double { let x = sin(Double(n) * 12.9898 + 78.233) * 43758.5453; return x - floor(x) }
        return (h(i * 3 + 1), h(i * 3 + 2), h(i * 3 + 3))
    }
}

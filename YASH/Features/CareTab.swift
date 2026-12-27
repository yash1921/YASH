import SwiftUI

/// The Care section: eye exercises and scalp massage, each with its streak and this week's days. Always here, even if you skip the auto prompt.
struct CareTab: View {
    @State private var open: CareKind?
    @State private var refresh = 0                 // bumped when a session closes so streaks redraw

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Water, then five-minute sessions. Finish one to grow its streak.")
                    .font(Theme.font(14, .medium)).foregroundStyle(Theme.sub)
                Spacer(minLength: 0)
            }.padding(.top, 8)
            WaterCard()
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(CareKind.allCases.enumerated()), id: \.element) { i, k in card(k, index: i) }
            }
        }
        .id(refresh)
        .fullScreenCover(item: $open, onDismiss: { refresh += 1 }) { k in
            switch k {
            case .eyes: EyeExerciseView(onDone: { open = nil }, standalone: true)
            case .scalp: ScalpMassageView(onDone: { open = nil })
            case .guasha: GuaShaView(onDone: { open = nil })
            }
        }
    }

    private func monthDone(_ k: CareKind) -> Int {
        let d = CareLog.days(k); return HabitLogic.monthDays(containing: Date()).filter { d.contains($0) }.count
    }

    /// Same look as a habit card: icon tile, streak, check circle, name, note, week squares.
    private func card(_ k: CareKind, index: Int) -> some View {
        let sk = Skin.of(.good)
        let tint = Theme.pastel(index)
        let streak = CareLog.streak(k), done = CareLog.doneToday(k)
        let note: String = { switch k { case .eyes: "7 exercises · 5 min"; case .scalp: "8 steps · 5 min"; case .guasha: "8 strokes · 5 min" } }()
        return Button { Haptic.tap(); open = k } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Image(systemName: k.symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.red)
                        .frame(width: 36, height: 36)
                        .background(.white, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    Spacer(minLength: 4)
                    if streak > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "flame.fill").font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFD84D), Color(hex: 0xFF8A1F)], startPoint: .top, endPoint: .bottom)))
                            Text("\(streak) day\(streak == 1 ? "" : "s")").foregroundStyle(Color(hex: 0xFFD84D).opacity(done ? 1 : 0.8))
                        }.font(Theme.font(13, done ? .bold : .semibold)).fixedSize().padding(.top, 8)
                        Spacer(minLength: 4)
                    }
                    Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy))
                        .foregroundStyle(done ? Color.black.opacity(0.62) : sk.sub)
                        .frame(width: 36, height: 36)
                        .background(done ? tint : sk.empty, in: Circle())
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(k.title).font(Theme.font(16)).foregroundStyle(sk.ink).lineLimit(1).minimumScaleFactor(0.85)
                    Text(note).font(Theme.font(12, .semibold)).foregroundStyle(sk.sub).lineLimit(1).minimumScaleFactor(0.75).frame(height: 16)
                }
                CareMonth(days: CareLog.days(k), tint: tint)
                Text("\(monthDone(k)) of \(HabitLogic.monthDays(containing: Date()).count) days").font(Theme.font(11, .semibold)).foregroundStyle(sk.sub)
            }
            .padding(11)
            .background(sk.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color(hex: 0xFFD84D).opacity(done ? 1 : 0), lineWidth: 3.5))
            .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }.buttonStyle(.plain)
    }
}



// MARK: Water

private let waterBlue = Color(red: 0.55, green: 0.82, blue: 1.0)

private struct GlassShape: Shape {
    func path(in r: CGRect) -> Path {
        let inset = r.width * 0.14, rad: CGFloat = 12
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - inset, y: r.maxY - rad))
        p.addQuadCurve(to: CGPoint(x: r.maxX - inset - rad, y: r.maxY), control: CGPoint(x: r.maxX - inset, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + inset + rad, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX + inset, y: r.maxY - rad), control: CGPoint(x: r.minX + inset, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

private struct WaveShape: Shape {
    var level: Double
    var phase: Double
    var amplitude: CGFloat
    var animatableData: AnimatablePair<Double, Double> { get { .init(level, phase) } set { level = newValue.first; phase = newValue.second } }
    func path(in r: CGRect) -> Path {
        var p = Path()
        let top = r.height * (1 - level)
        p.move(to: CGPoint(x: 0, y: r.height))
        p.addLine(to: CGPoint(x: 0, y: top))
        var x: CGFloat = 0
        while x <= r.width {
            p.addLine(to: CGPoint(x: x, y: top + sin(x / r.width * 2 * .pi * 1.6 + phase) * amplitude))
            x += 3
        }
        p.addLine(to: CGPoint(x: r.width, y: r.height)); p.closeSubpath()
        return p
    }
}

/// Tap to add a glass: the water rises, the count climbs, and the goal row fills in.
private struct WaterCard: View {
    @State private var count = WaterLog.count()
    @State private var goal = WaterLog.goal()
    @State private var streak = WaterLog.streak()
    @State private var splash = 0

    private var level: Double { min(1, Double(count) / Double(goal)) }
    private var litres: String { String(format: "%.2f L", Double(count * WaterLog.glassML) / 1000).replacingOccurrences(of: ".00 L", with: ".0 L") }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                glass
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text("Water").font(Theme.font(20, .heavy)).foregroundStyle(.white)
                        if streak > 0 {
                            HStack(spacing: 3) {
                                Image(systemName: "flame.fill").font(.system(size: 12)).foregroundStyle(Color(hex: 0xFFD84D))
                                Text("\(streak)").font(Theme.font(13, .heavy)).foregroundStyle(.white)
                            }.padding(.horizontal, 8).frame(height: 24).background(.white.opacity(0.16), in: Capsule())
                        }
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(count)").font(Theme.font(46, .heavy)).foregroundStyle(.white).contentTransition(.numericText())
                        Text("of \(goal) glasses").font(Theme.font(15, .bold)).foregroundStyle(.white.opacity(0.85))
                    }
                    Text(count >= goal ? "Goal reached. Well done, Yash!" : "\(litres) so far · \(goal - count) to go")
                        .font(Theme.font(13, .medium)).foregroundStyle(count >= goal ? Color(hex: 0xFFD84D) : .white.opacity(0.8))
                    HStack(spacing: 8) {
                        Button { add(1) } label: {
                            Label("Add a glass", systemImage: "plus").font(Theme.font(15, .heavy)).foregroundStyle(Theme.onAccent)
                                .padding(.horizontal, 14).frame(height: 40).background(.white, in: Capsule())
                        }.buttonStyle(.plain)
                        Button { add(-1) } label: {
                            Image(systemName: "minus").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                                .frame(width: 40, height: 40).background(.white.opacity(0.18), in: Circle())
                        }.buttonStyle(.plain).opacity(count == 0 ? 0.4 : 1).disabled(count == 0).accessibilityLabel("Remove a glass")
                    }
                }
                Spacer(minLength: 0)
            }
            // one drop per glass of the goal; tap one to set the count to it
            HStack(spacing: 4) {
                ForEach(0..<goal, id: \.self) { i in
                    Button { set(count == i + 1 ? i : i + 1) } label: {
                        Image(systemName: i < count ? "drop.fill" : "drop")
                            .font(.system(size: goal > 12 ? 13 : 18, weight: .semibold))
                            .foregroundStyle(i < count ? waterBlue : .white.opacity(0.45)).frame(maxWidth: .infinity, minHeight: 30)
                            .scaleEffect(i == count - 1 ? 1.12 : 1)
                    }.buttonStyle(.plain)
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: count)
            HStack {
                Text("Daily goal").font(Theme.font(13, .bold)).foregroundStyle(.white.opacity(0.8))
                Spacer()
                stepButton("minus") { setGoal(goal - 1) }
                Text("\(goal) glasses").font(Theme.font(14, .heavy)).foregroundStyle(.white).frame(minWidth: 84)
                stepButton("plus") { setGoal(goal + 1) }
            }
        }
        .padding(16).background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var glass: some View {
        TimelineView(.animation) { ctx in
            let ph = ctx.date.timeIntervalSinceReferenceDate * 2.2
            ZStack {
                GlassShape().fill(.white.opacity(0.10))
                WaveShape(level: level, phase: ph, amplitude: level > 0 && level < 1 ? 4 : 1)
                    .fill(LinearGradient(colors: [waterBlue.opacity(0.95), Color(red: 0.25, green: 0.55, blue: 0.95)], startPoint: .top, endPoint: .bottom))
                    .clipShape(GlassShape())
                // bubbles rising through the water
                ForEach(0..<5, id: \.self) { i in
                    let u = (ctx.date.timeIntervalSinceReferenceDate * (0.18 + Double(i) * 0.05) + Double(i) * 0.31).truncatingRemainder(dividingBy: 1)
                    Circle().fill(.white.opacity(0.45)).frame(width: 4 + CGFloat(i % 3) * 2, height: 4 + CGFloat(i % 3) * 2)
                        .offset(x: CGFloat(i - 2) * 14 + sin(u * 9 + Double(i)) * 4, y: 60 - 120 * u * max(level, 0.15))
                        .opacity(count > 0 ? 1 - u : 0)
                }
                GlassShape().stroke(.white.opacity(0.85), lineWidth: 3)
            }
        }
        .frame(width: 100, height: 140).scaleEffect(1 + CGFloat(splash % 2) * 0.05)
        .animation(.spring(response: 0.3, dampingFraction: 0.45), value: splash)
        .animation(.spring(response: 0.8, dampingFraction: 0.7), value: level)
        .contentShape(Rectangle()).onTapGesture { add(1) }
        .accessibilityElement().accessibilityLabel("Glass of water. Tap to add a glass").accessibilityAddTraits(.isButton)
    }

    private func stepButton(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); action() } label: {
            Image(systemName: icon).font(.system(size: 13, weight: .bold)).foregroundStyle(.white).frame(width: 32, height: 32).background(.white.opacity(0.18), in: Circle())
        }.buttonStyle(.plain)
    }

    private func add(_ d: Int) { set(count + d) }
    private func set(_ n: Int) {
        let before = count
        count = max(0, n); WaterLog.set(count); streak = WaterLog.streak(); splash += 1
        if count > before { count >= goal && before < goal ? Haptic.done() : Haptic.tap() } else { Haptic.tap() }
    }
    private func setGoal(_ g: Int) { goal = min(max(g, 1), 20); WaterLog.setGoal(goal); streak = WaterLog.streak() }
}


/// This month, laid out like the habit cards' calendar: one square per day, today lit when done.
private struct CareMonth: View {
    let days: Set<Date>
    let tint: Color
    private var grid: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 3), count: 7) }

    var body: some View {
        let sk = Skin.of(.good)
        let today = HabitLogic.startOfDay(Date())
        let month = HabitLogic.monthDays(containing: today)
        let blanks = month.first.map { (Calendar.current.component(.weekday, from: $0) - 2 + 7) % 7 } ?? 0
        VStack(spacing: 4) {
            LazyVGrid(columns: grid, spacing: 3) {
                ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { _, d in Text(d).font(Theme.font(10, .bold)).foregroundStyle(sk.sub) }
            }
            LazyVGrid(columns: grid, spacing: 3) {
                ForEach(0..<blanks, id: \.self) { _ in Color.clear.aspectRatio(1, contentMode: .fit) }
                ForEach(month, id: \.self) { day in
                    square(done: days.contains(day), isToday: day == today, future: day > today, sk: sk).aspectRatio(1, contentMode: .fit)
                }
            }
        }
    }

    @ViewBuilder private func square(done: Bool, isToday: Bool, future: Bool, sk: Skin) -> some View {
        let r = RoundedRectangle(cornerRadius: 4, style: .continuous)
        GeometryReader { g in
            let m = min(g.size.width, g.size.height)
            ZStack {
                if done {
                    if isToday {
                        r.fill(LinearGradient(colors: [Color(hex: 0xFFD84D), Color(hex: 0xFF8A1F)], startPoint: .top, endPoint: .bottom)).shadow(color: Color(hex: 0xFF8A1F).opacity(0.6), radius: 4)
                    } else { r.fill(tint.opacity(0.38)) }
                    Image(systemName: "checkmark").font(.system(size: m * 0.55, weight: .heavy))
                        .foregroundStyle(isToday ? Color.black.opacity(0.6) : sk.onTint.opacity(0.55))
                } else if isToday {
                    r.fill(tint.opacity(0.3)); r.strokeBorder(tint, lineWidth: 2)
                } else if future {
                    r.strokeBorder(sk.outline.opacity(0.45), lineWidth: 1.2)
                } else { r.fill(sk.empty.opacity(0.5)) }
            }
        }
    }
}

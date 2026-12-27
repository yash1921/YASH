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
            ForEach(CareKind.allCases) { k in card(k) }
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

    private func card(_ k: CareKind) -> some View {
        let streak = CareLog.streak(k), done = CareLog.doneToday(k)
        let blurb: String = { switch k { case .eyes: "Seven short exercises with moving eyes to follow."; case .scalp: "Eight gentle steps you can do sitting on your bed."; case .guasha: "Eight steps of lifting strokes for face and neck." } }()
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: k.symbol).font(.system(size: 24, weight: .semibold)).foregroundStyle(Theme.red)
                    .frame(width: 56, height: 56).background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(k.title).font(Theme.font(20, .heavy)).foregroundStyle(.white)
                    Text("\(k.minutes) min · \(blurb)").font(Theme.font(13, .medium)).foregroundStyle(.white.opacity(0.8)).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill").foregroundStyle(LinearGradient(colors: [Color(hex: 0xFFD84D), Color(hex: 0xFF8A1F)], startPoint: .top, endPoint: .bottom))
                    Text("\(streak)").font(Theme.font(20, .heavy)).foregroundStyle(.white).contentTransition(.numericText())
                    Text(streak == 1 ? "day" : "days").font(Theme.font(13, .bold)).foregroundStyle(.white.opacity(0.8))
                }
                Spacer(minLength: 0)
                ForEach(Array(CareLog.week(k).enumerated()), id: \.offset) { _, d in
                    VStack(spacing: 3) {
                        Circle().fill(d.done ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFE680), Color(hex: 0xFFB020)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white.opacity(0.18)))
                            .frame(width: 22, height: 22)
                            .overlay { if d.done { Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(Theme.red) } }
                        Text(d.day.formatted(.dateTime.weekday(.narrow))).font(Theme.font(10, .bold)).foregroundStyle(.white.opacity(0.7))
                    }
                }
            }
            Button { Haptic.tap(); open = k } label: {
                HStack(spacing: 6) {
                    Image(systemName: done ? "arrow.clockwise" : "play.fill")
                    Text(done ? "Done today. Do it again" : "Start")
                }
                .font(Theme.font(16, .heavy)).foregroundStyle(done ? .white : Theme.onAccent).frame(maxWidth: .infinity).frame(height: 48)
                .background(done ? Color.white.opacity(0.18) : Color.white, in: Capsule())
            }.buttonStyle(.plain)
        }
        .padding(16).background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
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

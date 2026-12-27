import SwiftUI

/// A guided five-minute gua sha routine. A front-facing face shows each stroke: the glowing stone glides the way the arrow points.
private struct Stroke { var from: CGPoint; var to: CGPoint; var bow: Double = 0 }      // bow bends the path a little

private struct GuaStep {
    var title: String, gist: String, how: String, symbol: String
    var seconds: Double
    var strokes: [Stroke]
    var period: Double = 3.4
}

private func mirror(_ s: Stroke) -> Stroke { Stroke(from: CGPoint(x: -s.from.x, y: s.from.y), to: CGPoint(x: -s.to.x, y: s.to.y), bow: -s.bow) }
private func pair(_ s: Stroke) -> [Stroke] { [s, mirror(s)] }

private let steps: [GuaStep] = [
    GuaStep(title: "Prepare", gist: "Clean face, oil or serum", how: "Wash your face and hands. Apply a facial oil or serum so the stone glides without pulling. Hold the stone flat against the skin.", symbol: "drop.fill", seconds: 25, strokes: []),
    GuaStep(title: "Neck", gist: "Collarbone up to the jaw", how: "Flat stone, light pressure. Sweep from the collarbone up the side of your neck to the jaw. Keep your chin level.", symbol: "arrow.up", seconds: 40,
            strokes: pair(Stroke(from: CGPoint(x: -0.28, y: 1.75), to: CGPoint(x: -0.5, y: 1.2)))),
    GuaStep(title: "Jawline", gist: "Chin out to the ear", how: "Cup the stone at your chin. Glide along the jawbone toward your ear, lifting slightly at the end.", symbol: "arrow.up.right", seconds: 40,
            strokes: pair(Stroke(from: CGPoint(x: -0.05, y: 1.1), to: CGPoint(x: -0.88, y: 0.42), bow: 0.12))),
    GuaStep(title: "Cheeks", gist: "Nose side out toward the ear", how: "Start beside your nose. Glide out and slightly up along the cheekbone toward your ear. Gentle, no tugging.", symbol: "arrow.up.right", seconds: 50,
            strokes: pair(Stroke(from: CGPoint(x: -0.18, y: 0.42), to: CGPoint(x: -0.86, y: 0.08), bow: 0.08))),
    GuaStep(title: "Under the eyes", gist: "Very light, inner to outer", how: "Use the smallest edge, with the lightest touch. From the inner corner, glide outward along the bone under your eye. Never press on the eyeball.", symbol: "eye", seconds: 35,
            strokes: pair(Stroke(from: CGPoint(x: -0.2, y: 0.02), to: CGPoint(x: -0.66, y: -0.02), bow: 0.05)), period: 3.0),
    GuaStep(title: "Brows and forehead", gist: "Between brows up and out", how: "Start between your brows. Sweep up and out toward the hairline. Then glide along the brow bone, from the nose outward.", symbol: "arrow.up", seconds: 45,
            strokes: pair(Stroke(from: CGPoint(x: -0.1, y: -0.52), to: CGPoint(x: -0.62, y: -1.02), bow: 0.1)) + pair(Stroke(from: CGPoint(x: -0.14, y: -0.4), to: CGPoint(x: -0.8, y: -0.44), bow: -0.05))),
    GuaStep(title: "Drain down", gist: "Temples down the sides", how: "Rest the stone at your temples. Glide down in front of the ears, along the sides of your neck, to the collarbone. This finishes the routine.", symbol: "arrow.down", seconds: 40,
            strokes: pair(Stroke(from: CGPoint(x: -0.98, y: -0.3), to: CGPoint(x: -0.62, y: 1.7), bow: 0.1))),
    GuaStep(title: "Rest", gist: "Eyes closed, let it soak in", how: "Close your eyes and breathe slowly. Let the oil soak in. Rinse the stone, and drink a glass of water.", symbol: "leaf.fill", seconds: 25, strokes: []),
]

private let items = steps.map { GuideItem(symbol: $0.symbol, title: $0.title, gist: $0.gist, seconds: $0.seconds) }

struct GuaShaView: View {
    var onDone: () -> Void
    var startStep: Int = -1

    @State private var step = -1
    @State private var stepStart = Date()
    @State private var phase: Phase = .guide
    @State private var showList = false
    private enum Phase { case guide, reward }
    private var total: Double { steps.reduce(0) { $0 + $1.seconds } }

    var body: some View {
        ZStack {
            Theme.red.ignoresSafeArea()
            if phase == .reward {
                RewardView(kind: .guasha, onDone: onDone).transition(.opacity)
            } else {
                WeatherAmbience().ignoresSafeArea()
                VStack(spacing: 14) {
                    topBar
                    if step < 0 { intro } else { session }
                }
                .padding(.horizontal, 20).padding(.bottom, 16)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showList) {
            VStack(spacing: 12) {
                Text("All eight steps").font(Theme.font(22, .heavy)).foregroundStyle(.white).padding(.top, 22)
                GuideList(items: items, current: step) { showList = false; go($0) }.padding(.horizontal, 16)
                Spacer(minLength: 0)
            }
            .presentationDetents([.large]).presentationBackground(Theme.red)
        }
        .onAppear { if startStep >= 0 { step = startStep; stepStart = Date().addingTimeInterval(-5) } }
    }

    private var topBar: some View {
        HStack {
            if step >= 0 {
                Button { Haptic.tap(); showList = true } label: {
                    HStack(spacing: 6) { Image(systemName: "list.bullet"); Text("\(step + 1) of \(steps.count)") }
                        .font(Theme.font(15, .heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 14).frame(height: 36).background(Color.white.opacity(0.16), in: Capsule())
                }.buttonStyle(.plain)
            } else {
                Text("Gua sha").font(Theme.font(15, .heavy)).foregroundStyle(.white.opacity(0.85))
            }
            Spacer()
            Button { Haptic.tap(); onDone() } label: {
                Text(step < 0 ? "Close" : "Stop").font(Theme.font(15, .bold)).foregroundStyle(.white)
                    .padding(.horizontal, 16).frame(height: 36).background(Color.white.opacity(0.16), in: Capsule())
            }.buttonStyle(.plain)
        }.padding(.top, 8)
    }

    private var intro: some View {
        ScrollView {
            VStack(spacing: 16) {
                FaceView(step: nil, t: 0).frame(height: 190)
                VStack(spacing: 6) {
                    Text("Gua sha").font(Theme.font(32, .heavy)).foregroundStyle(.white)
                    Text("About 5 minutes. You need a gua sha stone and a little facial oil or serum. Light pressure, a low angle, always moving upward and outward. Tap a step to start from it.")
                        .font(Theme.font(15, .medium)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                }
                GuideList(items: items, current: nil) { go($0) }
                Text("Gua sha is a relaxing skin-care routine. It can make your face feel less puffy for a while, but it does not change your face for good. Skip it on broken, sunburnt or very inflamed skin, and stop if it hurts or leaves bruises.")
                    .font(Theme.font(12, .medium)).foregroundStyle(.white.opacity(0.65)).multilineTextAlignment(.center)
            }
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { bigButton("Start from the beginning") { go(0) }.padding(.top, 6) }
    }

    private var session: some View {
        let st = steps[min(step, steps.count - 1)]
        return TimelineView(.animation) { ctx in
            let t = max(0, ctx.date.timeIntervalSince(stepStart))
            let cue = FaceView.cue(st, t: t)
            VStack(spacing: 12) {
                FaceView(step: st, t: t).frame(height: 330)
                VStack(spacing: 6) {
                    Text(st.title).font(Theme.font(30, .heavy)).foregroundStyle(.white)
                    Text(cue).font(Theme.font(19, .bold)).foregroundStyle(Color(hex: 0xFFD84D)).id(cue)
                    Text(st.how).font(Theme.font(14, .medium)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                        .padding(.horizontal, 6).fixedSize(horizontal: false, vertical: true)
                }
                .animation(.easeInOut(duration: 0.3), value: cue)
                Spacer(minLength: 0)
                let before = steps.prefix(step).reduce(0) { $0 + $1.seconds }
                let left = Int(max(0, total - before - t).rounded(.up))
                VStack(spacing: 8) {
                    GuideProgress(fraction: (before + t) / total)
                    HStack {
                        Text("\(left / 60):\(String(format: "%02d", left % 60)) left").font(Theme.font(13, .bold)).foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        Button { Haptic.tap(); next() } label: { Text(step == steps.count - 1 ? "Finish" : "Next").font(Theme.font(14, .heavy)).foregroundStyle(.white) }.buttonStyle(.plain)
                    }
                }
            }
            .onChange(of: t >= st.seconds) { _, over in if over { next() } }
        }
    }

    private func bigButton(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); action() } label: {
            Text(title).font(Theme.font(18, .heavy)).foregroundStyle(Theme.onAccent).frame(maxWidth: .infinity).frame(height: 54).background(Color.white, in: Capsule())
        }.buttonStyle(.plain)
    }

    private func go(_ s: Int) { withAnimation(.easeInOut(duration: 0.3)) { step = s }; stepStart = Date() }
    private func next() {
        if step >= steps.count - 1 {
            CareLog.record(.guasha)
            withAnimation(.easeInOut(duration: 0.4)) { phase = .reward }
        } else { Haptic.tap(); go(step + 1) }
    }
}

/// A simple front-facing face. Dotted arrows show each stroke; the glowing stone glides along them.
private struct FaceView: View {
    var step: GuaStep?
    var t: Double

    static func cue(_ s: GuaStep, t: Double) -> String {
        if s.strokes.isEmpty { return s.title == "Rest" ? (sin(2 * Double.pi * t / 8 - Double.pi / 2) > 0 ? "Breathe in slowly" : "Breathe out slowly") : "Clean face, a little oil" }
        let n = min(Int(t / s.period) + 1, Int(s.seconds / s.period))
        return "Stroke \(n)  ·  light and slow"
    }

    private func point(_ s: Stroke, _ u: Double) -> CGPoint {
        let x = s.from.x + (s.to.x - s.from.x) * u, y = s.from.y + (s.to.y - s.from.y) * u
        let dx = s.to.x - s.from.x, dy = s.to.y - s.from.y, len = max(0.001, (dx * dx + dy * dy).squareRoot())
        let bend = sin(Double.pi * u) * s.bow
        return CGPoint(x: x + (-dy / len) * bend, y: y + (dx / len) * bend)
    }

    var body: some View {
        GeometryReader { g in
            let S = min(g.size.width * 0.34, g.size.height * 0.275)
            let c = CGPoint(x: g.size.width / 2, y: g.size.height * 0.40)
            let P: (CGPoint) -> CGPoint = { CGPoint(x: c.x + $0.x * S, y: c.y + $0.y * S) }
            ZStack {
                // neck, head, ears
                Path { p in
                    p.move(to: P(CGPoint(x: -0.42, y: 1.05))); p.addLine(to: P(CGPoint(x: -0.46, y: 1.95)))
                    p.move(to: P(CGPoint(x: 0.42, y: 1.05))); p.addLine(to: P(CGPoint(x: 0.46, y: 1.95)))
                }.stroke(.white.opacity(0.4), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                Ellipse().fill(RadialGradient(colors: [.white.opacity(0.20), .white.opacity(0.07)], center: .center, startRadius: 0, endRadius: S * 1.3))
                    .overlay(Ellipse().stroke(.white.opacity(0.7), lineWidth: 2.5))
                    .frame(width: S * 1.9, height: S * 2.4).position(P(CGPoint(x: 0, y: -0.05)))
                ForEach([-1.0, 1.0], id: \.self) { side in
                    Capsule().fill(.white.opacity(0.12)).overlay(Capsule().stroke(.white.opacity(0.5), lineWidth: 2))
                        .frame(width: S * 0.14, height: S * 0.42).position(P(CGPoint(x: side * 0.98, y: 0.05)))
                    // eyes and brows
                    Capsule().fill(.white.opacity(0.75)).frame(width: S * 0.3, height: S * 0.07).position(P(CGPoint(x: side * 0.42, y: -0.15)))
                    Path { p in p.move(to: P(CGPoint(x: side * 0.2, y: -0.38))); p.addQuadCurve(to: P(CGPoint(x: side * 0.7, y: -0.4)), control: P(CGPoint(x: side * 0.45, y: -0.52))) }
                        .stroke(.white.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
                Path { p in p.move(to: P(CGPoint(x: 0, y: -0.1))); p.addLine(to: P(CGPoint(x: -0.07, y: 0.42))); p.addLine(to: P(CGPoint(x: 0.08, y: 0.42))) }
                    .stroke(.white.opacity(0.4), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                Path { p in p.move(to: P(CGPoint(x: -0.26, y: 0.74))); p.addQuadCurve(to: P(CGPoint(x: 0.26, y: 0.74)), control: P(CGPoint(x: 0, y: 0.9))) }
                    .stroke(.white.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))

                if let s = step {
                    ForEach(Array(s.strokes.enumerated()), id: \.offset) { _, k in
                        // the dotted guide with an arrowhead at its end
                        Path { p in
                            for i in 0...30 { let q = P(point(k, Double(i) / 30)); i == 0 ? p.move(to: q) : p.addLine(to: q) }
                        }.stroke(.white.opacity(0.45), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 7]))
                        arrow(k, P)
                    }
                    let f = (t / s.period).truncatingRemainder(dividingBy: 1)
                    let u = min(1, f / 0.78), e = u * u * (3 - 2 * u)
                    let a = f < 0.78 ? min(1, min(u * 6, (1 - u) * 6 + 0.3)) : 0
                    ForEach(Array(s.strokes.enumerated()), id: \.offset) { _, k in
                        let q = P(point(k, e))
                        ZStack {
                            Circle().fill(RadialGradient(colors: [Color(hex: 0xFFD84D).opacity(0.55), .clear], center: .center, startRadius: 0, endRadius: S * 0.3)).frame(width: S * 0.6, height: S * 0.6)
                            RoundedRectangle(cornerRadius: 6).fill(LinearGradient(colors: [Color(hex: 0xFFE680), Color(hex: 0xFFB020)], startPoint: .top, endPoint: .bottom))
                                .frame(width: S * 0.2, height: S * 0.13).shadow(color: Color(hex: 0xFFD84D).opacity(0.9), radius: 8)
                        }.position(q).opacity(a)
                    }
                    if s.strokes.isEmpty {
                        Image(systemName: s.title == "Rest" ? "leaf.fill" : "drop.fill").font(.system(size: S * 0.42)).foregroundStyle(Color(hex: 0xFFB070))
                            .scaleEffect(0.9 + 0.12 * sin(2 * Double.pi * t / 4)).position(P(CGPoint(x: 0, y: 0.3)))
                    }
                }
            }
        }
    }

    private func arrow(_ k: Stroke, _ P: (CGPoint) -> CGPoint) -> some View {
        let a = P(point(k, 0.93)), b = P(point(k, 1.0))
        let ang = atan2(b.y - a.y, b.x - a.x)
        return Path { p in
            p.move(to: b)
            p.addLine(to: CGPoint(x: b.x - 11 * cos(ang - 0.5), y: b.y - 11 * sin(ang - 0.5)))
            p.move(to: b)
            p.addLine(to: CGPoint(x: b.x - 11 * cos(ang + 0.5), y: b.y - 11 * sin(ang + 0.5)))
        }.stroke(.white.opacity(0.75), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }
}

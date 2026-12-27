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
            strokes: pair(Stroke(from: CGPoint(x: -0.1, y: -0.52), to: CGPoint(x: -0.62, y: -0.95), bow: 0.1)) + pair(Stroke(from: CGPoint(x: -0.14, y: -0.4), to: CGPoint(x: -0.8, y: -0.44), bow: -0.05))),
    GuaStep(title: "Drain down", gist: "Temples down the sides", how: "Rest the stone at your temples. Glide down in front of the ears, along the sides of your neck, to the collarbone. This finishes the routine.", symbol: "arrow.down", seconds: 40,
            strokes: pair(Stroke(from: CGPoint(x: -0.98, y: -0.3), to: CGPoint(x: -0.62, y: 1.7), bow: 0.1))),
    GuaStep(title: "Rest", gist: "Eyes closed, let it soak in", how: "Close your eyes and breathe slowly. Let the oil soak in. Rinse the stone, and drink a glass of water.", symbol: "leaf.fill", seconds: 25, strokes: []),
]

/// The same eight steps for an electric tool: low setting, always moving, never resting in one spot.
private let electricHow: [String] = [
    "Wash your face. Apply a water-based serum or conductive gel. Pick the lowest setting on your tool, and switch it on before it touches your skin.",
    "Keep the tool moving, never resting. Glide from the collarbone up the side of your neck to the jaw. Skip the front of the throat.",
    "Start at the chin and glide along the jaw to the ear. Keep the head flat on the skin and keep it moving.",
    "From beside the nose, glide out toward the ear along the cheekbone. Slow, even passes, with more gel if it drags.",
    "Use the lowest setting, or switch it off here. Glide very lightly from the inner corner outward along the bone. Keep it off the eyelid.",
    "From between the brows, glide up and out toward the hairline. Keep moving, and don't linger on the bone.",
    "Switch the tool off. Sweep from the temples down in front of the ears and along the neck, with the tool or just your hands.",
    "Switch it off and wipe it clean. Close your eyes, breathe slowly, and let the serum soak in. Drink a glass of water.",
]

private let items = steps.map { GuideItem(symbol: $0.symbol, title: $0.title, gist: $0.gist, seconds: $0.seconds) }

struct GuaShaView: View {
    var onDone: () -> Void
    var startStep: Int = -1

    @AppStorage("yash.guasha.electric") private var electric = false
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
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Gua sha.").font(Theme.font(38, .heavy)).foregroundStyle(.white)
                    Text(electric ? "Five minutes with your electric tool and a water-based serum. Lowest setting, always moving, always upward and outward. Check your tool's manual for time and intensity."
                                  : "Five minutes with your stone and a little facial oil. Light pressure, a low angle, always upward and outward. Tap any line to begin from there.")
                        .font(Theme.font(16, .medium)).foregroundStyle(.white.opacity(0.85)).lineSpacing(3).animation(nil, value: electric)
                }.padding(.top, 14)
                modePicker
                GuideList(items: items, current: nil, plain: true) { go($0) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { bigButton("Start") { go(0) }.padding(.top, 6) }
    }

    private var modePicker: some View {
        HStack(spacing: 0) {
            ForEach([false, true], id: \.self) { e in
                Button { Haptic.tap(); withAnimation(.snappy) { electric = e } } label: {
                    Text(e ? "Electric tool" : "Stone by hand").font(Theme.font(15, .bold))
                        .foregroundStyle(electric == e ? Theme.onAccent : .white)
                        .frame(maxWidth: .infinity).frame(height: 40)
                        .background(electric == e ? Color.white : Color.clear, in: Capsule())
                }.buttonStyle(.plain)
            }
        }
        .padding(3).background(Color.white.opacity(0.16), in: Capsule())
    }

    private var session: some View {
        let st = steps[min(step, steps.count - 1)]
        return TimelineView(.animation) { ctx in
            let t = max(0, ctx.date.timeIntervalSince(stepStart))
            let cue = FaceView.cue(st, t: t, electric: electric)
            VStack(spacing: 12) {
                FaceView(step: st, t: t, electric: electric).frame(height: 330)
                VStack(spacing: 6) {
                    Text(st.title).font(Theme.font(30, .heavy)).foregroundStyle(.white)
                    Text(cue).font(Theme.font(19, .bold)).foregroundStyle(Color(hex: 0xFFD84D)).id(cue)
                    Text(electric ? electricHow[min(step, electricHow.count - 1)] : st.how).font(Theme.font(14, .medium)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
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
    var electric = false

    static func per(_ s: GuaStep, _ e: Bool) -> Double { s.period * (e ? 1.3 : 1) }

    static func cue(_ s: GuaStep, t: Double, electric: Bool = false) -> String {
        if s.strokes.isEmpty { return s.title == "Rest" ? (sin(2 * Double.pi * t / 8 - Double.pi / 2) > 0 ? "Breathe in slowly" : "Breathe out slowly") : "Clean face, a little oil" }
        let n = min(Int(t / per(s, electric)) + 1, Int(s.seconds / per(s, electric)))
        return electric ? "Pass \(n)  ·  keep it moving" : "Stroke \(n)  ·  light and slow"
    }

    private func point(_ s: Stroke, _ u: Double) -> CGPoint {
        let x = s.from.x + (s.to.x - s.from.x) * u, y = s.from.y + (s.to.y - s.from.y) * u
        let dx = s.to.x - s.from.x, dy = s.to.y - s.from.y, len = max(0.001, (dx * dx + dy * dy).squareRoot())
        let bend = sin(Double.pi * u) * s.bow
        return CGPoint(x: x + (-dy / len) * bend, y: y + (dx / len) * bend)
    }

    var body: some View {
        GeometryReader { g in
            let S = min(g.size.width * 0.34, g.size.height * 0.25)
            let c = CGPoint(x: g.size.width / 2, y: g.size.height * 0.47)
            let P: (CGPoint) -> CGPoint = { CGPoint(x: c.x + $0.x * S, y: c.y + $0.y * S) }
            ZStack {
                FaceBase().frame(width: g.size.width, height: g.size.height)
                if let s = step {
                    ForEach(Array(s.strokes.enumerated()), id: \.offset) { _, k in
                        // the dotted guide with an arrowhead at its end
                        Path { p in
                            for i in 0...30 { let q = P(point(k, Double(i) / 30)); i == 0 ? p.move(to: q) : p.addLine(to: q) }
                        }.stroke(.white.opacity(0.45), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 7]))
                        arrow(k, P)
                    }
                    let f = (t / Self.per(s, electric)).truncatingRemainder(dividingBy: 1)
                    let u = min(1, f / 0.78), e = u * u * (3 - 2 * u)
                    let a = f < 0.78 ? min(1, min(u * 6, (1 - u) * 6 + 0.3)) : 0
                    ForEach(Array(s.strokes.enumerated()), id: \.offset) { _, k in
                        let q = P(point(k, e))
                        ZStack {
                            Circle().fill(RadialGradient(colors: [Color(hex: 0xFFD84D).opacity(0.55), .clear], center: .center, startRadius: 0, endRadius: S * 0.3)).frame(width: S * 0.6, height: S * 0.6)
                            tool(S, t)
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

    @ViewBuilder private func tool(_ S: CGFloat, _ t: Double) -> some View {
        if electric {
            let pulse = 0.5 + 0.5 * sin(t * 14)                  // a quick shimmer, like the tool buzzing
            ZStack {
                Circle().stroke(Color(hex: 0xFFD84D).opacity(0.5 * pulse), lineWidth: 2).frame(width: S * (0.26 + 0.1 * pulse))
                Capsule().fill(LinearGradient(colors: [Color(hex: 0xF7E1D6), Color(hex: 0xD7A89A)], startPoint: .top, endPoint: .bottom))
                    .frame(width: S * 0.2, height: S * 0.2)
                    .overlay(Circle().fill(Color(hex: 0xFFD84D)).frame(width: S * 0.05).shadow(color: Color(hex: 0xFFD84D), radius: 4))
                    .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
            }
        } else {
            RoundedRectangle(cornerRadius: S * 0.07, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0xF4C2CB), Color(hex: 0xD98BA0)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: S * 0.07, style: .continuous).stroke(.white.opacity(0.55), lineWidth: 1))
                .frame(width: S * 0.24, height: S * 0.15)
                .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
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


/// The face drawn with real colour: skin that shades toward the jaw, hair, brows, eyes, nose, lips, neck and a shirt collar.
private struct FaceBase: View {
    var body: some View {
        Canvas { ctx, size in
            let S = min(size.width * 0.34, size.height * 0.25)
            let c = CGPoint(x: size.width / 2, y: size.height * 0.47)
            func P(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: c.x + x * S, y: c.y + y * S) }
            let skin = Color(hex: 0xD3996E), skinLight = Color(hex: 0xE2AC84), skinDeep = Color(hex: 0xA9704B)
            let hairDark = Color(hex: 0x1C130F), brow = Color(hex: 0x2A1D17)
            // shirt
            var shirt = Path()
            shirt.move(to: P(-2.4, 2.6))
            shirt.addCurve(to: P(-0.52, 1.72), control1: P(-2.2, 1.95), control2: P(-1.0, 1.82))
            shirt.addQuadCurve(to: P(0.52, 1.72), control: P(0, 2.25))
            shirt.addCurve(to: P(2.4, 2.6), control1: P(1.0, 1.82), control2: P(2.2, 1.95))
            shirt.closeSubpath()
            ctx.fill(shirt, with: .linearGradient(Gradient(colors: [Color(hex: 0xEDE6DA), Color(hex: 0xBDB3A4)]), startPoint: P(0, 1.7), endPoint: P(0, 2.6)))
            // neck, shaded under the jaw
            var neck = Path()
            neck.move(to: P(-0.5, 0.6)); neck.addLine(to: P(-0.52, 1.85)); neck.addQuadCurve(to: P(0.52, 1.85), control: P(0, 2.2)); neck.addLine(to: P(0.5, 0.6)); neck.closeSubpath()
            ctx.fill(neck, with: .linearGradient(Gradient(colors: [skinDeep, skin]), startPoint: P(0, 0.9), endPoint: P(0, 1.7)))
            // hair behind the head
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - S * 1.12, y: c.y - S * 1.7, width: S * 2.24, height: S * 2.0)), with: .color(hairDark))
            // ears
            for sd in [-1.0, 1.0] {
                let r = CGRect(x: c.x + sd * S * 0.96 - S * 0.11, y: c.y - S * 0.28, width: S * 0.22, height: S * 0.52)
                ctx.fill(Path(ellipseIn: r), with: .color(skin))
                ctx.stroke(Path(ellipseIn: r.insetBy(dx: S * 0.05, dy: S * 0.1)), with: .color(skinDeep.opacity(0.7)), lineWidth: 1.4)
            }
            // face
            var f = Path()
            f.move(to: P(0, -1.36))
            f.addCurve(to: P(0.95, -0.35), control1: P(0.66, -1.36), control2: P(0.95, -0.92))
            f.addCurve(to: P(0.7, 0.86), control1: P(0.95, 0.3), control2: P(0.92, 0.62))
            f.addCurve(to: P(0, 1.2), control1: P(0.52, 1.12), control2: P(0.24, 1.2))
            f.addCurve(to: P(-0.7, 0.86), control1: P(-0.24, 1.2), control2: P(-0.52, 1.12))
            f.addCurve(to: P(-0.95, -0.35), control1: P(-0.92, 0.62), control2: P(-0.95, 0.3))
            f.addCurve(to: P(0, -1.36), control1: P(-0.95, -0.92), control2: P(-0.66, -1.36))
            f.closeSubpath()
            ctx.fill(f, with: .linearGradient(Gradient(colors: [skinLight, skin]), startPoint: P(-0.4, -1), endPoint: P(0.5, 1.2)))
            // cheeks
            for sd in [-1.0, 1.0] {
                ctx.fill(Path(ellipseIn: CGRect(x: c.x + sd * S * 0.5 - S * 0.26, y: c.y + S * 0.18, width: S * 0.52, height: S * 0.36)),
                         with: .radialGradient(Gradient(colors: [Color(hex: 0xE0856A).opacity(0.28), .clear]), center: P(sd * 0.5, 0.36), startRadius: 0, endRadius: S * 0.26))
            }
            // hair on top, with the hairline
            var h = Path()
            h.move(to: P(-1.02, -0.35))
            h.addCurve(to: P(0, -1.62), control1: P(-1.12, -1.5), control2: P(-0.6, -1.7))
            h.addCurve(to: P(1.02, -0.35), control1: P(0.6, -1.7), control2: P(1.12, -1.5))
            h.addCurve(to: P(0.6, -0.98), control1: P(1.0, -0.7), control2: P(0.9, -0.9))
            h.addCurve(to: P(0, -1.2), control1: P(0.4, -1.07), control2: P(0.2, -1.2))
            h.addCurve(to: P(-0.6, -0.98), control1: P(-0.2, -1.2), control2: P(-0.4, -1.07))
            h.addCurve(to: P(-1.02, -0.35), control1: P(-0.9, -0.9), control2: P(-1.0, -0.7))
            h.closeSubpath()
            ctx.fill(h, with: .linearGradient(Gradient(colors: [Color(hex: 0x3A2A22), hairDark]), startPoint: P(-0.3, -1.6), endPoint: P(0.4, -0.9)))
            for i in 0..<9 {
                var st = Path(); let x = -0.7 + Double(i) * 0.175
                st.move(to: P(x * 0.6, -1.22 + abs(x) * 0.25)); st.addQuadCurve(to: P(x * 1.15, -1.55 + x * x * 0.4), control: P(x * 0.95, -1.5))
                ctx.stroke(st, with: .color(Color(hex: 0x6B574C).opacity(0.35)), lineWidth: 1)
            }
            // brows
            for sd in [-1.0, 1.0] {
                var b = Path(); b.move(to: P(sd * 0.16, -0.4)); b.addQuadCurve(to: P(sd * 0.72, -0.44), control: P(sd * 0.45, -0.58))
                ctx.stroke(b, with: .color(brow), style: StrokeStyle(lineWidth: S * 0.06, lineCap: .round))
                // eyes
                let ex = sd * 0.42, ey = -0.16, w = 0.2
                var eye = Path(); eye.move(to: P(ex - w, ey + 0.01))
                eye.addQuadCurve(to: P(ex + w, ey + 0.01), control: P(ex, ey - 0.2))
                eye.addQuadCurve(to: P(ex - w, ey + 0.01), control: P(ex, ey + 0.1))
                ctx.fill(eye, with: .color(Color(hex: 0xF4EFE9)))
                ctx.drawLayer { l in
                    l.clip(to: eye)
                    l.fill(Path(ellipseIn: CGRect(x: P(ex, ey).x - S * 0.075, y: P(ex, ey).y - S * 0.085, width: S * 0.15, height: S * 0.15)), with: .color(Color(hex: 0x4A2E1F)))
                    l.fill(Path(ellipseIn: CGRect(x: P(ex, ey).x - S * 0.035, y: P(ex, ey).y - S * 0.045, width: S * 0.07, height: S * 0.07)), with: .color(.black))
                    l.fill(Path(ellipseIn: CGRect(x: P(ex, ey).x + S * 0.01, y: P(ex, ey).y - S * 0.07, width: S * 0.035, height: S * 0.035)), with: .color(.white.opacity(0.9)))
                }
                var lid = Path(); lid.move(to: P(ex - w, ey + 0.01)); lid.addQuadCurve(to: P(ex + w, ey + 0.01), control: P(ex, ey - 0.2))
                ctx.stroke(lid, with: .color(brow), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                var crease = Path(); crease.move(to: P(ex - w * 0.8, ey - 0.07)); crease.addQuadCurve(to: P(ex + w * 0.8, ey - 0.07), control: P(ex, ey - 0.28))
                ctx.stroke(crease, with: .color(skinDeep.opacity(0.5)), lineWidth: 1.2)
            }
            // nose
            var bridge = Path(); bridge.move(to: P(0.07, -0.2)); bridge.addQuadCurve(to: P(0.14, 0.38), control: P(0.1, 0.1))
            ctx.stroke(bridge, with: .color(skinDeep.opacity(0.45)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            var base = Path(); base.move(to: P(-0.17, 0.42)); base.addQuadCurve(to: P(0.17, 0.42), control: P(0, 0.54))
            ctx.stroke(base, with: .color(skinDeep.opacity(0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            for sd in [-1.0, 1.0] { ctx.fill(Path(ellipseIn: CGRect(x: c.x + sd * S * 0.09 - S * 0.035, y: c.y + S * 0.42, width: S * 0.07, height: S * 0.045)), with: .color(Color(hex: 0x6E4130).opacity(0.8))) }
            // lips
            var up = Path(); up.move(to: P(-0.28, 0.77)); up.addQuadCurve(to: P(0, 0.72), control: P(-0.12, 0.68)); up.addQuadCurve(to: P(0.28, 0.77), control: P(0.12, 0.68)); up.addQuadCurve(to: P(-0.28, 0.77), control: P(0, 0.8))
            ctx.fill(up, with: .color(Color(hex: 0xA85A4A)))
            var lo = Path(); lo.move(to: P(-0.26, 0.78)); lo.addQuadCurve(to: P(0.26, 0.78), control: P(0, 0.98)); lo.addQuadCurve(to: P(-0.26, 0.78), control: P(0, 0.8))
            ctx.fill(lo, with: .color(Color(hex: 0xBF6E5C)))
        }
    }
}

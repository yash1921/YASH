import SwiftUI

/// A guided five-minute scalp massage you can do sitting on the bed. A top-down head shows where the fingertips go.
private enum Motion {
    case breathe
    case circles(spots: [CGPoint], radius: Double, period: Double)
    case sweep(lines: [(CGPoint, CGPoint)], period: Double)
    case pulse(spots: [CGPoint], period: Double)
}

private struct MassageStep {
    var title: String, gist: String, how: String, symbol: String
    var seconds: Double
    var motion: Motion
}

/// How hard to press in each step: 1 light, 2 medium, 3 firm.
private let pressures = [1, 1, 2, 2, 3, 1, 3, 1]

private let steps: [MassageStep] = [
    MassageStep(title: "Warm up", gist: "Warm palms, three slow breaths", how: "Rub your palms together until warm. Rest them lightly on your head and take three slow breaths.", symbol: "hands.sparkles.fill", seconds: 20, motion: .breathe),
    MassageStep(title: "Temples", gist: "Small circles at the sides", how: "Fingertips on both temples. Press lightly and make small slow circles. The skin moves with your fingers.", symbol: "circle.dotted", seconds: 45,
                motion: .circles(spots: [CGPoint(x: -0.78, y: -0.2), CGPoint(x: 0.78, y: -0.2)], radius: 0.09, period: 1.6)),
    MassageStep(title: "Front to crown", gist: "Sweep from hairline to top", how: "Start at the hairline. Slide your fingertips back over the top of your head, then return. Gentle pressure.", symbol: "arrow.up", seconds: 45,
                motion: .sweep(lines: [(CGPoint(x: -0.3, y: -0.8), CGPoint(x: -0.3, y: 0.1)), (CGPoint(x: 0.3, y: -0.8), CGPoint(x: 0.3, y: 0.1))], period: 5)),
    MassageStep(title: "Crown circles", gist: "Slow circles on top", how: "Spread your fingers across the top of your head. Circle slowly, moving the scalp over the bone. Don't scratch.", symbol: "target", seconds: 60,
                motion: .circles(spots: [CGPoint(x: -0.32, y: -0.05), CGPoint(x: 0.32, y: -0.05), CGPoint(x: 0, y: -0.38), CGPoint(x: 0, y: 0.3)], radius: 0.1, period: 2.0)),
    MassageStep(title: "Back of head", gist: "Base of the skull", how: "Move to the back and the base of your skull. Small firm circles, then breathe out as you press.", symbol: "arrow.down.to.line", seconds: 45,
                motion: .circles(spots: [CGPoint(x: -0.4, y: 0.7), CGPoint(x: 0.4, y: 0.7)], radius: 0.09, period: 1.8)),
    MassageStep(title: "Behind the ears", gist: "Soft circles behind each ear", how: "Fingertips just behind both ears. Very light, small circles. This area is sensitive, so go gently.", symbol: "ear", seconds: 30,
                motion: .circles(spots: [CGPoint(x: -0.86, y: 0.2), CGPoint(x: 0.86, y: 0.2)], radius: 0.06, period: 1.5)),
    MassageStep(title: "Press and lift", gist: "Press, lift, release", how: "Fingers spread. Press down firmly, lift the scalp gently away from the skull, hold, release. Move around the head.", symbol: "hand.tap.fill", seconds: 40,
                motion: .pulse(spots: [CGPoint(x: -0.5, y: -0.42), CGPoint(x: 0.5, y: -0.42), CGPoint(x: -0.58, y: 0.2), CGPoint(x: 0.58, y: 0.2), CGPoint(x: 0, y: 0.58), CGPoint(x: 0, y: -0.05)], period: 4)),
    MassageStep(title: "Rest", gist: "Hands down, slow breaths", how: "Hands down. Close your eyes and breathe slowly. Feel the warmth in your scalp.", symbol: "leaf.fill", seconds: 15, motion: .breathe),
]

private let items = steps.map { GuideItem(symbol: $0.symbol, title: $0.title, gist: $0.gist, seconds: $0.seconds) }

struct ScalpMassageView: View {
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
                RewardView(kind: .scalp, onDone: onDone).transition(.opacity)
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
                GuideList(items: items, current: step, plain: true) { showList = false; go($0) }.padding(.horizontal, 16)
                Spacer(minLength: 0)
            }
            .presentationDetents([.large]).presentationBackground(Theme.red)
        }
        .onAppear { if startStep >= 0 { step = startStep; stepStart = Date().addingTimeInterval(-6) } }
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
                Text("Scalp massage").font(Theme.font(15, .heavy)).foregroundStyle(.white.opacity(0.85))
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
                    Text("Scalp massage.").font(Theme.font(30, .heavy)).foregroundStyle(.white)
                    Text("Fingertips only, never nails.").font(Theme.font(16, .medium)).foregroundStyle(.white.opacity(0.8))
                }.padding(.top, 14)
                GuideList(items: items, current: nil, plain: true) { go($0) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { bigButton("Start") { go(0) }.padding(.top, 6) }
    }

    private var session: some View {
        let st = steps[min(step, steps.count - 1)]
        return TimelineView(.animation) { ctx in
            let t = max(0, ctx.date.timeIntervalSince(stepStart))
            VStack(spacing: 12) {
                HeadView(step: st, t: t).frame(height: 300)
                VStack(spacing: 6) {
                    Text(st.title).font(Theme.font(30, .heavy)).foregroundStyle(.white)
                    Text(HeadView.cue(st, t: t)).font(Theme.font(19, .bold)).foregroundStyle(Color(hex: 0xFFD84D)).id(HeadView.cue(st, t: t))
                    PressureGauge(level: pressures[min(step, pressures.count - 1)])
                    Text(st.how).font(Theme.font(14, .medium)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                        .padding(.horizontal, 6).fixedSize(horizontal: false, vertical: true)
                }
                .animation(.easeInOut(duration: 0.3), value: HeadView.cue(st, t: t))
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
            CareLog.record(.scalp)
            withAnimation(.easeInOut(duration: 0.4)) { phase = .reward }
        } else { Haptic.tap(); go(step + 1) }
    }
}

/// Top-down head: front at the top. Glowing fingertips show where to press and how to move.
private struct HeadView: View {
    var step: MassageStep?
    var t: Double

    static func cue(_ s: MassageStep, t: Double) -> String {
        switch s.motion {
        case .breathe: return sin(2 * Double.pi * t / 8 - Double.pi / 2) > 0 ? "Breathe in slowly" : "Breathe out slowly"
        case .circles: return Int(t / 12) % 2 == 0 ? "Small slow circles" : "Keep the circles light"
        case .sweep(_, let p): return sin(2 * Double.pi * t / p) > 0 ? "Front to back" : "Back to front"
        case .pulse(_, let p): let q = t.truncatingRemainder(dividingBy: p) / p; return q < 0.35 ? "Press down" : q < 0.7 ? "Lift gently" : "Release"
        }
    }

    private var breatheGlow: Double {
        guard let s = step, case .breathe = s.motion else { return 0 }
        return 0.5 + 0.5 * sin(2 * Double.pi * t / 8)
    }

    private func dots() -> [(CGPoint, Double)] {
        guard let s = step else { return [] }
        let w = 2 * Double.pi
        switch s.motion {
        case .breathe: return []
        case .circles(let spots, let r, let p):
            return spots.enumerated().map { i, c in
                let a = (c.x < 0 ? -1.0 : 1.0) * w * t / p + Double(i) * 0.7
                return (CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)), 1)
            }
        case .sweep(let lines, let p):
            let u = 0.5 - 0.5 * cos(w * t / p)
            return lines.map { (CGPoint(x: $0.0.x + ($0.1.x - $0.0.x) * u, y: $0.0.y + ($0.1.y - $0.0.y) * u), 1) }
        case .pulse(let spots, let p):
            let q = t.truncatingRemainder(dividingBy: p) / p
            let k = q < 0.35 ? 1.0 - q / 0.35 * 0.35 : q < 0.7 ? 0.65 + (q - 0.35) / 0.35 * 0.6 : 1.25 - (q - 0.7) / 0.3 * 0.25
            return spots.map { ($0, k) }
        }
    }

    var body: some View {
        GeometryReader { g in
            let R = min(g.size.width * 0.30, g.size.height * 0.30)
            let c = CGPoint(x: g.size.width / 2, y: g.size.height * 0.45)
            let pt: (CGPoint) -> CGPoint = { CGPoint(x: c.x + $0.x * R, y: c.y + $0.y * R) }
            let glow = breatheGlow
            ZStack {
                HeadBase(glow: glow).frame(width: g.size.width, height: g.size.height)
                Text("FRONT").font(Theme.font(10, .heavy)).tracking(1.5).foregroundStyle(.white.opacity(0.65)).position(x: c.x - R * 0.62, y: c.y - R * 1.3)
                Text("BACK").font(Theme.font(10, .heavy)).tracking(1.5).foregroundStyle(.white.opacity(0.65)).position(x: c.x, y: c.y + R * 1.16)
                if let s = step, case .breathe = s.motion {
                    Image(systemName: "hands.sparkles.fill").font(.system(size: R * 0.7)).foregroundStyle(Color(hex: 0xFFB070)).scaleEffect(0.9 + 0.15 * glow).position(c)
                }
                ForEach(Array(dots().enumerated()), id: \.offset) { _, d in
                    let q = pt(d.0)
                    let outward = hypot(d.0.x, d.0.y) < 0.25 ? Double.pi / 2 : atan2(d.0.y, d.0.x)
                    FingerView(R: R, depth: min(1, max(0, (1.25 - d.1) / 0.6)))
                        .frame(width: R * 2.2, height: R * 2.2)
                        .rotationEffect(.radians(outward)).position(q)
                }
            }
        }
    }
}


private func hr(_ i: Int, _ k: Int) -> Double { let v = sin(Double(i * 127 + k * 311)) * 43758.5453; return v - v.rounded(.down) }

/// The head seen from above, drawn with real colour: dark hair swirling from the crown, a sliver of forehead, the nose, ears and shoulders.
private struct HeadBase: View {
    var glow: Double
    var body: some View {
        Canvas { ctx, size in
            let R = min(size.width * 0.30, size.height * 0.30)
            let c = CGPoint(x: size.width / 2, y: size.height * 0.45)
            let skin = Color(hex: 0xC98F63), skinDeep = Color(hex: 0x9C6642)
            // shoulders in a cream shirt
            var sh = Path()
            sh.move(to: CGPoint(x: c.x - R * 2.4, y: size.height + 20))
            sh.addCurve(to: CGPoint(x: c.x - R * 1.15, y: c.y + R * 1.38), control1: CGPoint(x: c.x - R * 2.4, y: c.y + R * 1.7), control2: CGPoint(x: c.x - R * 1.8, y: c.y + R * 1.4))
            sh.addQuadCurve(to: CGPoint(x: c.x + R * 1.15, y: c.y + R * 1.38), control: CGPoint(x: c.x, y: c.y + R * 1.12))
            sh.addCurve(to: CGPoint(x: c.x + R * 2.4, y: size.height + 20), control1: CGPoint(x: c.x + R * 1.8, y: c.y + R * 1.4), control2: CGPoint(x: c.x + R * 2.4, y: c.y + R * 1.7))
            sh.closeSubpath()
            ctx.fill(sh, with: .linearGradient(Gradient(colors: [Color(hex: 0xEDE6DA), Color(hex: 0xB9AFA0)]), startPoint: CGPoint(x: c.x, y: c.y + R * 1.2), endPoint: CGPoint(x: c.x, y: size.height)))
            // ears
            for side in [-1.0, 1.0] {
                let r = CGRect(x: c.x + side * R * 1.0 - R * 0.11, y: c.y - R * 0.2, width: R * 0.22, height: R * 0.46)
                ctx.fill(Path(ellipseIn: r), with: .linearGradient(Gradient(colors: [skin, skinDeep]), startPoint: CGPoint(x: r.minX, y: r.minY), endPoint: CGPoint(x: r.maxX, y: r.maxY)))
                ctx.stroke(Path(ellipseIn: r.insetBy(dx: R * 0.05, dy: R * 0.09)), with: .color(skinDeep.opacity(0.8)), lineWidth: 1.6)
            }
            // forehead sliver and nose tip beyond the hairline
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - R * 0.62, y: c.y - R * 1.2, width: R * 1.24, height: R * 0.42)), with: .color(skin))
            let nose = CGRect(x: c.x - R * 0.14, y: c.y - R * 1.4, width: R * 0.28, height: R * 0.5)
            ctx.fill(Path(ellipseIn: nose), with: .linearGradient(Gradient(colors: [Color(hex: 0xD9A27A), skinDeep]), startPoint: CGPoint(x: nose.midX, y: nose.minY), endPoint: CGPoint(x: nose.midX, y: nose.maxY)))
            // the hair
            let hair = CGRect(x: c.x - R * 0.98, y: c.y - R * 1.04, width: R * 1.96, height: R * 2.08)
            ctx.fill(Path(ellipseIn: hair), with: .radialGradient(Gradient(colors: [Color(hex: 0x33261F), Color(hex: 0x120B09)]), center: CGPoint(x: c.x, y: c.y + R * 0.1), startRadius: 0, endRadius: R))
            let whorl = CGPoint(x: c.x + R * 0.06, y: c.y + R * 0.14)
            ctx.drawLayer { l in
                l.clip(to: Path(ellipseIn: hair))
                for i in 0..<130 {
                    let a = Double(i) / 130 * 2 * Double.pi + hr(i, 1) * 0.04
                    let r0 = R * (0.03 + 0.16 * hr(i, 2)), r1 = R * (0.8 + 0.4 * hr(i, 3))
                    let sw = 0.16 + 0.14 * hr(i, 4)
                    var p = Path()
                    p.move(to: CGPoint(x: whorl.x + cos(a) * r0, y: whorl.y + sin(a) * r0))
                    p.addQuadCurve(to: CGPoint(x: whorl.x + cos(a + sw) * r1, y: whorl.y + sin(a + sw) * r1),
                                   control: CGPoint(x: whorl.x + cos(a + sw * 0.15) * r1 * 0.62, y: whorl.y + sin(a + sw * 0.15) * r1 * 0.62))
                    let hi = hr(i, 5) > 0.82
                    l.stroke(p, with: .color(hi ? Color(hex: 0x7A6256).opacity(0.55) : Color(hex: 0x4B3B33).opacity(0.38)), lineWidth: hi ? 1.5 : 1)
                }
            }
            // a soft sheen across the top
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - R * 0.7, y: c.y - R * 0.95, width: R * 1.1, height: R * 0.7)),
                     with: .radialGradient(Gradient(colors: [.white.opacity(0.16), .clear]), center: CGPoint(x: c.x - R * 0.2, y: c.y - R * 0.6), startRadius: 0, endRadius: R * 0.55))
            if glow > 0 {
                ctx.fill(Path(ellipseIn: hair), with: .radialGradient(Gradient(colors: [Color(hex: 0xFFB070).opacity(0.3 * glow), .clear]), center: c, startRadius: 0, endRadius: R))
            }
        }
    }
}


private struct PressureGauge: View {
    let level: Int
    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(1...3, id: \.self) { i in
                    Capsule().fill(i <= level ? Color(hex: 0xFFD84D) : Color.white.opacity(0.22)).frame(width: 18, height: 6 + CGFloat(i) * 2)
                }
            }.frame(height: 14, alignment: .bottom)
            Text(level == 1 ? "Light pressure" : level == 2 ? "Medium pressure" : "Firm pressure")
                .font(Theme.font(14, .bold)).foregroundStyle(.white.opacity(0.9))
        }
    }
}

/// A fingertip seen from above. The tip sits at the centre and the finger reaches out behind it.
/// When it presses (depth 1) the pad spreads, a ring ripples under it and the shadow tightens; when it lifts, the shadow drifts away.
private struct FingerView: View {
    let R: CGFloat
    let depth: Double
    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let w = R * 0.17, L = R * 0.95
            let d = CGFloat(depth)
            let skin = Color(hex: 0xD9A27A), deep = Color(hex: 0xA9704B)
            // ripple and glow where the pad lands
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - R * 0.3, y: c.y - R * 0.3, width: R * 0.6, height: R * 0.6)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFD84D).opacity(0.18 + 0.4 * depth), .clear]), center: c, startRadius: 0, endRadius: R * 0.3))
            let ring = R * (0.12 + 0.06 * d)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - ring, y: c.y - ring, width: ring * 2, height: ring * 2)), with: .color(Color(hex: 0xFFD84D).opacity(0.25 + 0.6 * depth)), lineWidth: 2)
            // shadow on the hair: far and soft when lifted, close and dark when pressing
            let off = (1 - d) * w * 0.7
            var body = Path(roundedRect: CGRect(x: c.x - w * 0.5, y: c.y - w * 0.55, width: L, height: w * 1.1), cornerRadius: w * 0.55)
            ctx.drawLayer { l in
                l.translateBy(x: off * 0.4, y: off)
                l.fill(body, with: .color(.black.opacity(0.18 + 0.2 * depth)))
            }
            // the finger
            ctx.fill(body, with: .linearGradient(Gradient(colors: [Color(hex: 0xE5B08A), skin, deep]), startPoint: CGPoint(x: c.x, y: c.y - w * 0.55), endPoint: CGPoint(x: c.x, y: c.y + w * 0.55)))
            for f in [0.5, 0.74] {
                var k = Path(); k.move(to: CGPoint(x: c.x + L * f, y: c.y - w * 0.32)); k.addQuadCurve(to: CGPoint(x: c.x + L * f, y: c.y + w * 0.32), control: CGPoint(x: c.x + L * f - 3, y: c.y))
                ctx.stroke(k, with: .color(deep.opacity(0.55)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            }
            // the pad flattens a little as it presses
            let pad = CGRect(x: c.x - w * (0.5 + 0.1 * d), y: c.y - w * (0.5 + 0.12 * d), width: w * (1 + 0.2 * d), height: w * (1 + 0.24 * d))
            ctx.fill(Path(ellipseIn: pad), with: .color(Color(hex: 0xF0C6A6).opacity(0.35 + 0.4 * depth)))
            // the nail
            let nail = CGRect(x: c.x + w * 0.42, y: c.y - w * 0.3, width: w * 0.85, height: w * 0.6)
            ctx.fill(Path(roundedRect: nail, cornerRadius: w * 0.22), with: .color(Color(hex: 0xF1D9CB)))
            ctx.stroke(Path(roundedRect: nail, cornerRadius: w * 0.22), with: .color(deep.opacity(0.5)), lineWidth: 1)
        }
    }
}

import SwiftUI

/// Guided eye exercises, about five minutes. Each one has a moving illustration to follow and a short cue.
/// Shown after the landing page in the morning and at night, and from the Yash menu any time.
enum EyeWindow {
    /// "morning", "night", or nil in the afternoon and evening.
    static func current(_ date: Date = Date()) -> String? {
        let h = Calendar.current.component(.hour, from: date)
        if (4..<12).contains(h) { return "morning" }
        if h >= 19 || h < 4 { return "night" }
        return nil
    }
    private static func key(_ w: String) -> String { "yash.eyes." + w }
    private static func day(_ date: Date) -> String { date.formatted(.iso8601.year().month().day()) }
    /// True when we are in a window and today's session for it has not been done or skipped.
    static func pending(_ date: Date = Date()) -> Bool {
        guard let w = current(date) else { return false }
        return UserDefaults.standard.string(forKey: key(w)) != day(date)
    }
    static func markHandled(_ date: Date = Date()) {
        if let w = current(date) { UserDefaults.standard.set(day(date), forKey: key(w)) }
    }
}

private enum Move { case horizontal, vertical, circle, figureEight, nearFar, blink, palming }

private struct Exercise {
    var move: Move
    var title: String
    var seconds: Double
    var how: String
    var symbol: String
    var gist: String
}

private var guideItems: [GuideItem] { exercises.map { GuideItem(symbol: $0.symbol, title: $0.title, gist: $0.gist, seconds: $0.seconds) } }

private let exercises: [Exercise] = [
    Exercise(move: .horizontal, title: "Left and right", seconds: 40, how: "Keep your head still. Follow the dot with your eyes only, as far as is comfortable.", symbol: "arrow.left.and.right", gist: "Slide your eyes side to side"),
    Exercise(move: .vertical, title: "Up and down", seconds: 40, how: "Slowly follow the dot up, then down. Do not tilt your head.", symbol: "arrow.up.and.down", gist: "Look up, then down"),
    Exercise(move: .circle, title: "Circles", seconds: 48, how: "Trace the big circle with your eyes. First clockwise, then the other way.", symbol: "arrow.triangle.2.circlepath", gist: "Trace a big circle, both ways"),
    Exercise(move: .figureEight, title: "Figure eight", seconds: 48, how: "Draw a sideways 8 with your eyes. Smooth and slow, no rushing.", symbol: "infinity", gist: "Draw a sideways 8"),
    Exercise(move: .nearFar, title: "Near and far", seconds: 48, how: "Hold your thumb at arm's length. Look at it, then at something far away. Repeat.", symbol: "scope", gist: "Thumb up close, then far away"),
    Exercise(move: .blink, title: "Soft blinks", seconds: 24, how: "Blink gently and fully, like closing a curtain. This spreads moisture over your eyes.", symbol: "eye", gist: "Blink gently and fully"),
    Exercise(move: .palming, title: "Palming", seconds: 52, how: "Rub your palms warm. Cup them over closed eyes, no pressure. Breathe slowly and rest.", symbol: "hands.sparkles.fill", gist: "Warm palms over closed eyes"),
]

struct EyeExerciseView: View {
    var onDone: () -> Void
    var startStep: Int = -1                       // -1 = intro; used by the DEBUG screens
    var standalone = false                        // opened from the Care tab: skipping does not mark the day as handled

    @State private var step = -1
    @State private var stepStart = Date()
    @State private var finished = false
    @State private var showList = false

    private var total: Double { exercises.reduce(0) { $0 + $1.seconds } }

    var body: some View {
        ZStack {
            Theme.red.ignoresSafeArea()
            WeatherAmbience().ignoresSafeArea()
            if finished { RewardView(kind: .eyes, onDone: onDone).transition(.opacity) }
            else { VStack(spacing: 14) {
                topBar
                if step < 0 { intro }
                else { session }
            }
            .padding(.horizontal, 20).padding(.bottom, 16) }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showList) {
            VStack(spacing: 12) {
                Text("All seven exercises").font(Theme.font(22, .heavy)).foregroundStyle(.white).padding(.top, 22)
                GuideList(items: guideItems, current: step, plain: true) { i in showList = false; go(to: i) }.padding(.horizontal, 16)
                Spacer(minLength: 0)
            }
            .presentationDetents([.large]).presentationBackground(Theme.red)
        }
        .onAppear { if startStep >= 0 { step = startStep; stepStart = Date().addingTimeInterval(-6) } }
    }

    // MARK: Pieces

    private var topBar: some View {
        HStack {
            if step >= 0 && !finished {
                Button { Haptic.tap(); showList = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "list.bullet"); Text("\(step + 1) of \(exercises.count)")
                    }
                    .font(Theme.font(15, .heavy)).foregroundStyle(.white)
                    .padding(.horizontal, 14).frame(height: 36).background(Color.white.opacity(0.16), in: Capsule())
                }.buttonStyle(.plain).accessibilityLabel("Show all exercises")
            } else {
                Text(finished ? "" : "Eye exercises").font(Theme.font(15, .heavy)).foregroundStyle(.white.opacity(0.85))
            }
            Spacer()
            if !finished {
                Button { Haptic.tap(); if !standalone { EyeWindow.markHandled() }; onDone() } label: {
                    Text("Skip").font(Theme.font(15, .bold)).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(height: 36).background(Color.white.opacity(0.16), in: Capsule())
                }.buttonStyle(.plain)
            }
        }.padding(.top, 8)
    }

    private var intro: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TimelineView(.animation) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate
                    let b = t.truncatingRemainder(dividingBy: 4.2)               // a quick blink every few seconds
                    let open = b < 0.25 ? max(0.08, abs(b - 0.125) / 0.125) : 1
                    EyePair(offset: CGSize(width: sin(t * 0.9) * 26, height: sin(t * 0.55) * 7), openness: open, converge: 0, glow: 0)
                        .frame(height: 96).frame(maxWidth: .infinity)
                }.padding(.top, 6)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Rest your eyes.").font(Theme.font(38, .heavy)).foregroundStyle(.white)
                    Text("Five minutes, seven small things. Sit back, keep your head still, and let only your eyes move. Tap any line to begin from there.")
                        .font(Theme.font(16, .medium)).foregroundStyle(.white.opacity(0.85)).lineSpacing(3)
                }.padding(.top, 14)
                GuideList(items: guideItems, current: nil, plain: true) { go(to: $0) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { bigButton("Start") { go(to: 0) }.padding(.top, 6) }
    }

    private var session: some View {
        let ex = exercises[min(step, exercises.count - 1)]
        return TimelineView(.animation) { ctx in
            let t = max(0, ctx.date.timeIntervalSince(stepStart))
            let p = EyeMotion.sample(ex.move, t: t, length: ex.seconds)
            VStack(spacing: 14) {
                EyePair(offset: CGSize(width: p.x * 28, height: p.y * 13), openness: p.openness, converge: p.converge, glow: p.glow)
                    .frame(height: 96).padding(.top, 4)
                Stage(move: ex.move, p: p).frame(height: 210)
                VStack(spacing: 6) {
                    Text(ex.title).font(Theme.font(30, .heavy)).foregroundStyle(.white)
                    Text(p.cue).font(Theme.font(19, .bold)).foregroundStyle(Color(hex: 0xFFD84D)).id(p.cue)
                        .transition(.opacity)
                    Text(ex.how).font(Theme.font(14, .medium)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                        .padding(.horizontal, 6).fixedSize(horizontal: false, vertical: true)
                }
                .animation(.easeInOut(duration: 0.3), value: p.cue)
                Spacer(minLength: 0)
                progress(t: t, ex: ex)
            }
            .onChange(of: t >= ex.seconds) { _, over in if over { next() } }
        }
    }

    private func progress(t: Double, ex: Exercise) -> some View {
        let before = exercises.prefix(step).reduce(0) { $0 + $1.seconds }
        let left = Int(max(0, total - before - t).rounded(.up))
        return VStack(spacing: 8) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.2))
                    Capsule().fill(LinearGradient(colors: [Color(hex: 0xFFD84D), .orange], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * min(1, (before + t) / total))
                        .shadow(color: Color(hex: 0xFFD84D).opacity(0.6), radius: 4)
                }
            }.frame(height: 8)
            HStack {
                Text("\(left / 60):\(String(format: "%02d", left % 60)) left").font(Theme.font(13, .bold)).foregroundStyle(.white.opacity(0.85))
                Spacer()
                Button { Haptic.tap(); next() } label: {
                    Text(step == exercises.count - 1 ? "Finish" : "Next").font(Theme.font(14, .heavy)).foregroundStyle(.white)
                }.buttonStyle(.plain)
            }
        }
    }

    private func bigButton(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); action() } label: {
            Text(title).font(Theme.font(18, .heavy)).foregroundStyle(Theme.onAccent).frame(maxWidth: .infinity).frame(height: 54)
                .background(Color.white, in: Capsule())
        }.buttonStyle(.plain)
    }

    private func go(to s: Int) { withAnimation(.easeInOut(duration: 0.3)) { step = s }; stepStart = Date() }
    private func next() {
        if step >= exercises.count - 1 {
            CareLog.record(.eyes); if !standalone { EyeWindow.markHandled() }
            withAnimation(.easeInOut(duration: 0.4)) { finished = true }
        } else { Haptic.tap(); go(to: step + 1) }
    }
}

// MARK: Motion

private struct Sample { var x = 0.0, y = 0.0, openness = 1.0, converge = 0.0, glow = 0.0, scale = 1.0, cue = "" }

private enum EyeMotion {
    static let period: [Move: Double] = [.horizontal: 5, .vertical: 5, .circle: 6, .figureEight: 6, .nearFar: 8, .blink: 1.5]

    /// Where the dot is (and how the eyes look) `t` seconds into an exercise.
    static func sample(_ m: Move, t: Double, length: Double) -> Sample {
        var s = Sample()
        let w = 2 * Double.pi
        switch m {
        case .horizontal:
            s.x = sin(w * t / 5); s.cue = s.x > 0.05 ? "Look right" : s.x < -0.05 ? "Look left" : "Centre"
            s.cue = cos(w * t / 5) > 0 ? (s.x >= 0 ? "Slowly to the right" : "Slowly back left") : (s.x >= 0 ? "Slowly back" : "Slowly to the left")
        case .vertical:
            s.y = -sin(w * t / 5); s.cue = cos(w * t / 5) > 0 ? (s.y <= 0 ? "Slowly up" : "Slowly back up") : (s.y <= 0 ? "Slowly back" : "Slowly down")
        case .circle:
            let cw = t < length / 2, a = (cw ? 1.0 : -1.0) * w * t / 6
            s.x = sin(a); s.y = -cos(a); s.cue = cw ? "Clockwise" : "Anticlockwise"
        case .figureEight:
            let a = w * t / 6; s.x = sin(a); s.y = sin(2 * a) / 2; s.cue = "Follow the 8, nice and smooth"
        case .nearFar:
            let k = 0.5 + 0.5 * cos(w * t / 8)          // 1 = near, 0 = far
            let e = k * k * (3 - 2 * k)
            s.converge = e; s.scale = 0.45 + 1.1 * e; s.cue = k > 0.5 ? "Look at your thumb, up close" : "Now look far away"
        case .blink:
            let ph = (t.truncatingRemainder(dividingBy: 1.5)) / 1.5
            s.openness = ph < 0.22 ? 1 - 0.95 * sin(Double.pi * ph / 0.22) : 1
            s.cue = "Blink... and relax"
        case .palming:
            s.openness = 0.06; s.glow = 0.5 + 0.5 * sin(w * t / 8)
            s.cue = sin(w * t / 8 - Double.pi / 2) > 0 ? "Breathe in slowly" : "Breathe out slowly"
        }
        return s
    }

    /// The path the dot follows, for the faint guide line.
    static func trail(_ m: Move) -> [CGPoint] {
        let n = 120
        func pts(_ f: (Double) -> (Double, Double)) -> [CGPoint] { (0...n).map { let (x, y) = f(Double($0) / Double(n)); return CGPoint(x: x, y: y) } }
        let w = 2 * Double.pi
        switch m {
        case .horizontal: return pts { u in (sin(w * u), 0) }
        case .vertical: return pts { u in (0, -sin(w * u)) }
        case .circle: return pts { u in (sin(w * u), -cos(w * u)) }
        case .figureEight: return pts { u in (sin(w * u), sin(2 * w * u) / 2) }
        default: return []
        }
    }
}

// MARK: Illustrations

private struct EyeShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.midY), control: CGPoint(x: r.midX, y: r.midY - r.height))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.midY), control: CGPoint(x: r.midX, y: r.midY + r.height))
        return p
    }
}

/// Two friendly eyes that look where you should look. `converge` pulls them toward the nose, `openness` blinks.
private struct EyePair: View {
    var offset: CGSize
    var openness: Double
    var converge: Double
    var glow: Double

    var body: some View {
        HStack(spacing: 18) { eye(side: -1); eye(side: 1) }
    }

    private func eye(side: CGFloat) -> some View {
        ZStack {
            ZStack {
                Color.white
                Circle().fill(RadialGradient(colors: [Color(red: 0.32, green: 0.62, blue: 0.80), Color(red: 0.10, green: 0.28, blue: 0.42)],
                                             center: .center, startRadius: 2, endRadius: 20))
                    .frame(width: 40, height: 40)
                    .overlay(Circle().fill(.black).frame(width: 17, height: 17))
                    .overlay(Circle().fill(.white).frame(width: 7, height: 7).offset(x: -6, y: -7))
                    .offset(x: offset.width - side * converge * 14, y: offset.height)
            }
            .clipShape(EyeShape())
            EyeShape().stroke(.white, lineWidth: 3.5)
            if glow > 0 {      // warm palms resting over the eyes
                Circle().fill(RadialGradient(colors: [Color(hex: 0xFFB070).opacity(0.55 + 0.35 * glow), .clear], center: .center, startRadius: 0, endRadius: 52))
                    .frame(width: 104, height: 104).blendMode(.plusLighter)
            }
        }
        .frame(width: 118, height: 62)
        .scaleEffect(y: max(0.06, openness))
    }
}

/// The panel with the guide line and the glowing dot.
private struct Stage: View {
    var move: Move
    var p: Sample

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let ax = w / 2 - 30, ay = h / 2 - 30
            let c = CGPoint(x: w / 2, y: h / 2)
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.card)
                Path { path in
                    let pts = EyeMotion.trail(move)
                    for (i, q) in pts.enumerated() {
                        let pt = CGPoint(x: c.x + q.x * ax, y: c.y + q.y * ay)
                        i == 0 ? path.move(to: pt) : path.addLine(to: pt)
                    }
                }
                .stroke(.white.opacity(0.28), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 7]))
                if move == .palming {
                    VStack(spacing: 6) {
                        Image(systemName: "hands.sparkles.fill").font(.system(size: 46)).foregroundStyle(Color(hex: 0xFFB070))
                            .scaleEffect(0.9 + 0.2 * p.glow)
                        Text("Hands over closed eyes").font(Theme.font(14, .bold)).foregroundStyle(.white.opacity(0.85))
                    }
                } else if move == .blink {
                    Circle().fill(.white.opacity(0.9)).frame(width: 18, height: 18).scaleEffect(p.openness).position(c)
                } else {
                    let r: CGFloat = move == .nearFar ? 10 * p.scale : 11
                    Circle().fill(RadialGradient(colors: [Color(hex: 0xFFE680), Color(hex: 0xFFB020)], center: .center, startRadius: 0, endRadius: r))
                        .frame(width: r * 2, height: r * 2)
                        .shadow(color: Color(hex: 0xFFD84D).opacity(0.85), radius: 12)
                        .position(x: c.x + p.x * ax, y: c.y + p.y * ay)
                }
            }
        }
    }
}

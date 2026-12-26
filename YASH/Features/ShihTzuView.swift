import SwiftUI

private func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
private func ease(_ p: Double) -> Double { let c = min(max(p, 0), 1); return c * c * (3 - 2 * c) }

/// The simulation behind the opening-screen dog. A different little story every launch (fetch, meeting friends,
/// a nap, and Christmas gifts around Christmas). You can pet any dog by touching it, and in fetch you can throw the ball.
final class DogWorld {
    enum Scene: Int, CaseIterable { case fetch, friends, nap, christmas, xmasTree, xmasFeast, xmasFriends }
    enum Style { case bow, santa, pigtails, plain }
    enum Carry { case none, ball, gift }
    struct Pup {
        var name: String?
        var style: Style = .bow
        var x = -60.0, hop = 0.0, scale = 0.85, look = 0.0, tilt = 0.0, squash = 0.0, mouth = 0.0
        var sleeping = false, petUntil = -1.0, petStart = -1.0, nameAlpha = 0.0
        var carry = Carry.none
    }
    struct Heart { var x: Double; var y: Double; var born: Double; var size: Double }
    private enum Mode { case entering, waiting, chasing, returning }
    private enum BallState { case carried, resting, held, flying }

    let ground = 160.0
    let scene: Scene
    var pups: [Pup]
    var hearts: [Heart] = []
    var W = 370.0, S = 1.0, t = 0.0
    var active = false, down = false
    private var lastT = 0.0, lastHeart = -1.0
    // fetch
    private var mode = Mode.entering
    private var ballState = BallState.carried
    private var ball = (x: 0.0, h: 0.0, vx: 0.0, vy: 0.0)
    private var waitStart = 0.0
    private var samples: [(x: Double, y: Double, t: Double)] = []
    var ballVisible: Bool { ballState != .carried }
    var ballPos: CGPoint { pt(ball.x, ground - ball.h - 7) }
    var showBubble: Bool { scene == .fetch && mode == .waiting && ballState == .resting }
    // christmas
    var giftX = 0.0, giftPop = 0.0, giftOpenAt = -10.0
    // christmas tree / feast
    var treeX: Double { W * 0.70 }
    var shakeAt = -10.0, ornaments = 0
    var plateX: Double { W * 0.68 }
    var cookiesLeft = 3, eatStart = -10.0, eatCounted = true, lastEat = 0.0
    var treeShake: Double { max(0, 1 - (t - shakeAt) / 1.6) }

    init() {
        let s = DogWorld.pick()
        scene = s
        let names = ["Tommy", "Jack", "Coco", "Bruno", "Milo", "Luna", "Max", "Daisy"].shuffled()
        switch s {
        case .christmas: pups = [Pup(style: .santa)]
        case .friends: pups = [Pup(style: .bow), Pup(name: names[0], style: .pigtails, scale: 0.8), Pup(name: names[1], style: .plain, scale: 0.88)]
        case .xmasFriends: pups = [Pup(style: .santa), Pup(name: names[0], style: .santa, scale: 0.8), Pup(name: names[1], style: .santa, scale: 0.88)]
        case .xmasTree, .xmasFeast: pups = [Pup(style: .santa)]
        default: pups = [Pup(style: .bow)]
        }
    }

    private static func pick() -> Scene {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-debug-scene"), i + 1 < a.count, let n = Int(a[i + 1]), let s = Scene(rawValue: n) { return s }
        #endif
        let c = Calendar.current, now = Date()
        let m = c.component(.month, from: now), d = c.component(.day, from: now)
        let last = UserDefaults.standard.integer(forKey: "yash.dogScene")
        let christmas = m == 12 && (20...26).contains(d) && Double.random(in: 0..<1) < 0.85
        let pool: [Scene] = christmas ? [.christmas, .xmasTree, .xmasFeast, .xmasFriends] : [.fetch, .friends, .nap]
        let s = pool.filter { $0.rawValue != last }.randomElement() ?? pool[0]
        UserDefaults.standard.set(s.rawValue, forKey: "yash.dogScene")
        return s
    }

    // MARK: movement helpers

    @discardableResult
    private func walk(_ i: Int, from a: Double, to b: Double, t0: Double, dur: Double) -> Bool {
        let p = (t - t0) / dur
        if p <= 0 { pups[i].x = a; return false }
        if p >= 1 { pups[i].x = b; return false }
        pups[i].x = a + (b - a) * (p * (2 - p))
        pups[i].look = b > a ? 1 : -1
        let ph = t * 14
        pups[i].hop = abs(sin(ph)) * 5; pups[i].tilt = sin(ph) * 0.07
        return true
    }
    private func jump(_ i: Int, since s: Double, every: Double = 4, for len: Double = 0.9, height h: Double = 9) {
        guard t > s else { return }
        let c = (t - s).truncatingRemainder(dividingBy: every)
        if c < len { pups[i].hop = abs(sin(c * 3.4)) * h; pups[i].mouth = 1 }
    }

    // MARK: update

    func update(now t: Double) {
        let dt = min(max(t - lastT, 0), 0.05)
        lastT = t; self.t = t
        for i in pups.indices {
            pups[i].hop = 0; pups[i].tilt = 0; pups[i].mouth = 0; pups[i].carry = .none
            pups[i].squash = sin(t * 2.2 + Double(i)) * 0.012
        }
        switch scene {
        case .christmas:
            walk(0, from: -50, to: W * 0.40, t0: 0.3, dur: 2.6)
            if t < 2.9 { pups[0].carry = .gift } else {
                giftX = W * 0.40 + 54; giftPop = ease((t - 2.9) / 0.4); pups[0].look = 1
                if t - giftOpenAt < 2.4 { pups[0].mouth = 1; pups[0].hop = abs(sin((t - giftOpenAt) * 9)) * 7 } else { jump(0, since: 3.6) }   // claps and bounces when the gift opens
            }
        case .xmasTree:
            walk(0, from: -50, to: W * 0.44, t0: 0.3, dur: 2.4)
            if t < 2.8 { pups[0].carry = .ball } else {
                pups[0].look = 1
                ornaments = min(5, max(0, Int((t - 3.2) / 1.5) + 1))
                if t > 3.2, t < 3.2 + 1.5 * 5 { let c = (t - 3.2).truncatingRemainder(dividingBy: 1.5); if c < 0.5 { pups[0].hop = abs(sin(c * 6.3)) * 9 } }
                if t - shakeAt < 1.6 { pups[0].hop = abs(sin((t - shakeAt) * 8)) * 8; pups[0].mouth = 1 }
            }
        case .xmasFeast:
            walk(0, from: -50, to: W * 0.40, t0: 0.3, dur: 2.4)
            if t >= 2.8 {
                pups[0].look = 1
                let e = t - eatStart
                if e >= 0.5 && !eatCounted { eatCounted = true; cookiesLeft = max(0, cookiesLeft - 1); lastEat = t }
                if e >= 0 && e < 1.9 {
                    pups[0].carry = e < 0.5 ? .none : .none
                    if e >= 0.5 { pups[0].mouth = sin(e * 20) > 0 ? 1 : 0; pups[0].hop = abs(sin(e * 10)) * 3 }
                } else {
                    if cookiesLeft == 0 && t - lastEat > 3 { cookiesLeft = 3 }
                    jump(0, since: 4, every: 5, for: 0.8, height: 7)
                }
            }
        case .fetch: stepFetch(dt)
        case .friends, .xmasFriends:
            walk(0, from: -50, to: W * 0.5, t0: 0.3, dur: 2.0)
            walk(0, from: W * 0.5, to: W * 0.22, t0: 2.6, dur: 0.9)
            if t > 2.4 && t < 2.6 { pups[0].hop = 6 }
            if t > 3.5 { pups[0].look = 1 }
            walk(1, from: W + 50, to: W * 0.5, t0: 3.4, dur: 1.8)
            walk(2, from: W + 50, to: W * 0.78, t0: 5.6, dur: 1.5)
            if t > 5.2 { pups[1].look = -1 } else if t > 5.2 - 0.01 { pups[1].look = 0 }
            if t >= 5.2 { pups[1].look = 1; pups[1].nameAlpha = ease((t - 5.2) / 0.5); if t < 5.7 { pups[1].hop = abs(sin((t - 5.2) * 6)) * 8 } }
            if t >= 7.1 { pups[2].look = -1; pups[2].nameAlpha = ease((t - 7.1) / 0.5); if t < 7.6 { pups[2].hop = abs(sin((t - 7.1) * 6)) * 8 } }
            if t > 8 { for i in 0..<3 { jump(i, since: 8 + Double(i) * 1.3, every: 5.5, for: 0.8, height: 7) } }
        case .nap:
            walk(0, from: -50, to: W * 0.5, t0: 0.3, dur: 2.2)
            if t >= 2.5 && t < 3.4 { let p = (t - 2.5) * 7; pups[0].look = sin(p) > 0 ? 1 : -1; pups[0].hop = abs(sin(p)) * 4 }
            pups[0].sleeping = t >= 3.4 && t > pups[0].petUntil + 2.5
            if pups[0].sleeping { pups[0].squash += 0.3 }
        }
        hearts.removeAll { t - $0.born > 1.3 }
        if ballState == .flying { stepBall(dt) }
    }

    // MARK: fetch

    private func stepFetch(_ dt: Double) {
        let home = W * 0.30
        switch mode {
        case .entering:
            walk(0, from: -50, to: home, t0: 0.3, dur: 2.6)
            pups[0].carry = .ball
            if t >= 2.9 { ball = (home + 54, 0, 0, 0); ballState = .resting; mode = .waiting; waitStart = t }
        case .waiting:
            pups[0].look = 1
            let w = t - waitStart
            if w > 3.5 { let c = (w - 3.5).truncatingRemainder(dividingBy: 3.2); if c < 0.9 { pups[0].hop = abs(sin(c * 3.5)) * 8 } }
        case .chasing:
            let dir = ball.x > pups[0].x ? 1.0 : -1.0
            let tx = ball.x - dir * 26
            run(toward: tx, speed: 215, dt)
            if ballState == .resting && abs(pups[0].x - tx) < 2 { ballState = .carried; mode = .returning }
        case .returning:
            pups[0].carry = .ball
            run(toward: home, speed: 170, dt)
            if abs(pups[0].x - home) < 2 { ball = (home + 54, 0, 0, 0); ballState = .resting; mode = .waiting; waitStart = t }
        }
        if ballState == .carried && mode != .entering { pups[0].carry = .ball }
    }

    private func run(toward tx: Double, speed: Double, _ dt: Double) {
        let d = tx - pups[0].x, step = speed * dt
        pups[0].look = d >= 0 ? 1 : -1
        if abs(d) <= step { pups[0].x = tx; return }
        pups[0].x += (d > 0 ? 1 : -1) * step
        let ph = t * 15
        pups[0].hop = abs(sin(ph)) * 6; pups[0].tilt = sin(ph) * 0.08
    }

    private func stepBall(_ dt: Double) {
        ball.vy -= 520 * dt
        ball.h += ball.vy * dt; ball.x += ball.vx * dt
        if ball.x < 14 { ball.x = 14; ball.vx = abs(ball.vx) * 0.6 }
        if ball.x > W - 14 { ball.x = W - 14; ball.vx = -abs(ball.vx) * 0.6 }
        if ball.h <= 0 {
            ball.h = 0
            if abs(ball.vy) > 70 { ball.vy = -ball.vy * 0.45 } else { ball.vy = 0 }
            ball.vx *= max(0, 1 - 2.4 * dt)
            if ball.vy == 0 && abs(ball.vx) < 14 { ball.vx = 0; ballState = .resting }
        }
    }

    // MARK: touch

    func touch(_ p: CGPoint, began: Bool) {
        guard active else { return }
        let x = Double(p.x), y = Double(p.y)
        if scene == .fetch {
            if began, mode == .waiting, ballState == .resting, hypot(x - ball.x, y - (ground - ball.h - 7)) < 30 { ballState = .held; samples = [] }
            if ballState == .held {
                ball.x = min(max(x, 14), W - 14); ball.h = max(0, ground - y - 7)
                samples.append((x, y, t)); samples.removeAll { t - $0.t > 0.15 }
                return
            }
        }
        if began || scene == .xmasTree {
            switch scene {
            case .christmas where giftPop > 0.9 && t - giftOpenAt > 2.6 && abs(x - giftX) < 24 && y > ground - 40:
                giftOpenAt = t; Haptic.done(); return
            case .xmasTree where abs(x - treeX) < 38 && y > ground - 105 && t - shakeAt > 0.25:
                shakeAt = t; Haptic.tap(); return
            case .xmasFeast where t >= 2.8 && cookiesLeft > 0 && t - eatStart > 1.9 && abs(x - plateX) < 44 && y > ground - 36:
                eatStart = t; eatCounted = false; Haptic.tap(); return
            default: break
            }
        }
        for i in pups.indices where pups[i].x > -20 && pups[i].x < W + 20 {
            let u = pups[i]
            if abs(x - u.x) < 36 * u.scale && abs(y - (ground - 46 * u.scale)) < 50 * u.scale {
                if began || t - lastHeart > 0.28 { pet(i, began: began) }
                if t >= pups[i].petUntil { pups[i].petStart = t }
                pups[i].petUntil = t + 1.4
            }
        }
    }

    private func pet(_ i: Int, began: Bool) {
        if began || t - lastHeart > 0.6 { Haptic.tap() }
        lastHeart = t
        hearts.append(Heart(x: pups[i].x + Double.random(in: -22...22), y: ground - 30 * pups[i].scale, born: t, size: Double.random(in: 6...10)))
    }

    func release() {
        guard ballState == .held else { return }
        var vx = 0.0, vy = 0.0
        if let a = samples.first, let b = samples.last, b.t - a.t > 0.02 {
            vx = (b.x - a.x) / (b.t - a.t); vy = -(b.y - a.y) / (b.t - a.t)
        }
        ball.vx = min(max(vx, -430), 430); ball.vy = min(max(vy, -380), 380)
        ballState = .flying; mode = .chasing; Haptic.tap()
    }
}

/// A little line-art scene on a single white thread: the ground, the trees and the grass are all stitched from one line.
struct ShihTzuView: View {
    var start: Date?
    var showThread = true
    @State private var world = DogWorld()

    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in draw(&ctx, size: size, now: tl.date) }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    let began = !world.down; world.down = true
                    world.touch(CGPoint(x: v.location.x / world.S, y: v.location.y / world.S), began: began)
                }
                .onEnded { _ in world.down = false; world.release() }
        )
        .accessibilityHidden(true)
    }

    private let line = StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round)
    private let thread = StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round)
    private let red = Theme.red

    // MARK: scene

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, now: Date) {
        let s = size.height / 190
        let W = size.width / s
        ctx.scaleBy(x: s, y: s)
        world.S = s; world.W = W
        guard let start else { return }
        let t = max(now.timeIntervalSince(start), 0)
        world.active = true
        world.update(now: t)

        if showThread { drawThread(&ctx, W: W, t: t) }
        if world.scene == .christmas { snow(&ctx, W: W, t: t) }
        if world.scene == .christmas && t >= 2.9 { gift(&ctx, x: world.giftX, scale: world.giftPop, t: t) }
        if world.scene == .xmasTree { tree(&ctx, t: t) }
        if world.scene == .xmasFeast && t >= 2.8 { plate(&ctx, t: t) }
        if world.ballVisible { ballGlyph(&ctx, at: world.ballPos, r: 7) }
        if world.scene == .nap, let p = world.pups.first, p.sleeping { zzz(&ctx, x: p.x + 30, t: t) }
        for p in world.pups where p.x > -70 && p.x < W + 70 { dog(&ctx, p, t: t) }
        if world.showBubble, let p = world.pups.first { bubble(&ctx, x: p.x + 8, t: t) }
        for h in world.hearts {
            let a = (t - h.born) / 1.3
            var c = ctx; c.opacity = min(1, (1 - a) * 1.6) * 0.95
            let pop = 0.4 + 0.6 * min(a * 7, 1)
            let hp = heart(at: pt(h.x + sin(a * 7 + h.x) * 5, h.y - a * 62), size: h.size * pop)
            c.fill(hp, with: .color(.white))
        }
    }

    // MARK: the thread

    private func threadPath(W: Double) -> Path {
        let g = 160.0
        var p = Path()
        p.move(to: pt(0, g))
        func tree(_ x: Double, _ h: Double, _ r: Double) {
            p.addLine(to: pt(x - 6, g))
            p.addCurve(to: pt(x, g - h), control1: pt(x + 4, g - h * 0.3), control2: pt(x - 5, g - h * 0.7))
            // the canopy is one looping stitch
            p.addArc(center: pt(x, g - h - r * 0.6), radius: r, startAngle: .degrees(90), endAngle: .degrees(90 + 335), clockwise: false)
            p.addCurve(to: pt(x + 8, g), control1: pt(x + 10, g - h * 0.8), control2: pt(x + 5, g - h * 0.3))
        }
        func sprig(_ x: Double) {
            p.addLine(to: pt(x, g))
            for i in 0..<3 {
                let b = x + Double(i) * 7
                p.addQuadCurve(to: pt(b + 7, g), control: pt(b + 3.5 + Double(i - 1) * 3, g - 12 + Double(abs(i - 1)) * 4))
            }
        }
        tree(W * 0.12, 42, 17)
        sprig(W * 0.30)
        p.addLine(to: pt(W * 0.58, g))
        p.addArc(center: pt(W * 0.58 + 13, g), radius: 13, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        sprig(W * 0.74)
        tree(W * 0.90, 32, 13)
        p.addLine(to: pt(W, g))
        return p
    }

    private func drawThread(_ ctx: inout GraphicsContext, W: Double, t: Double) {
        let path = threadPath(W: W)
        let prog = ease(t / 3.2)
        let drawn = path.trimmedPath(from: 0, to: max(prog, 0.001))
        ctx.stroke(drawn, with: .color(.white.opacity(0.72)), style: thread)
        if prog < 1, let tip = drawn.currentPoint {                 // the needle tip
            ctx.fill(Path(ellipseIn: CGRect(x: tip.x - 2.6, y: tip.y - 2.6, width: 5.2, height: 5.2)), with: .color(.white))
        }
    }

    // MARK: props

    private func heart(at c: CGPoint, size s: Double) -> Path {
        var p = Path()
        let x = Double(c.x), y = Double(c.y)
        p.move(to: pt(x, y + s))
        p.addCurve(to: pt(x - s, y - 0.15 * s), control1: pt(x - 0.35 * s, y + 0.65 * s), control2: pt(x - s, y + 0.35 * s))
        p.addCurve(to: pt(x, y - 0.35 * s), control1: pt(x - s, y - 0.85 * s), control2: pt(x - 0.1 * s, y - 0.8 * s))
        p.addCurve(to: pt(x + s, y - 0.15 * s), control1: pt(x + 0.1 * s, y - 0.8 * s), control2: pt(x + s, y - 0.85 * s))
        p.addCurve(to: pt(x, y + s), control1: pt(x + s, y + 0.35 * s), control2: pt(x + 0.35 * s, y + 0.65 * s))
        return p
    }

    private func ballGlyph(_ ctx: inout GraphicsContext, at c: CGPoint, r: Double) {
        let circle = Path(ellipseIn: CGRect(x: Double(c.x) - r, y: Double(c.y) - r, width: r * 2, height: r * 2))
        ctx.fill(circle, with: .color(red)); ctx.stroke(circle, with: .color(.white), style: line)
        var seam = Path()
        seam.addArc(center: pt(Double(c.x) - r * 1.1, Double(c.y)), radius: r * 0.9, startAngle: .degrees(-50), endAngle: .degrees(50), clockwise: false)
        seam.addArc(center: pt(Double(c.x) + r * 1.1, Double(c.y)), radius: r * 0.9, startAngle: .degrees(130), endAngle: .degrees(230), clockwise: false)
        ctx.stroke(seam, with: .color(.white), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
    }

    private func gift(_ ctx: inout GraphicsContext, x: Double, scale k: Double, t: Double) {
        var c = ctx
        c.translateBy(x: x, y: world.ground)
        let pop = 1 + sin(min(k, 1) * .pi) * 0.25
        c.scaleBy(x: k * pop, y: k * pop)
        let o = t - world.giftOpenAt
        let open: Double = o < 0 ? 0 : (o < 0.35 ? ease(o / 0.35) : (o < 2.1 ? 1 : (o < 2.4 ? 1 - ease((o - 2.1) / 0.3) : 0)))
        let box = Path(roundedRect: CGRect(x: -14, y: -24, width: 28, height: 24), cornerRadius: 3)
        c.fill(box, with: .color(red)); c.stroke(box, with: .color(.white.opacity(0.85)), style: line)
        var r = Path()
        r.move(to: pt(-14, -17)); r.addLine(to: pt(14, -17))
        r.move(to: pt(0, -17)); r.addLine(to: pt(0, 0))
        c.stroke(r, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        // the bow lifts off when it opens, and sparkles burst out
        var bow = c
        bow.translateBy(x: 0, y: -22 - 30 * open); bow.rotate(by: .radians(sin(t * 5) * 0.08 + open * 0.5))
        bow.stroke(Path(ellipseIn: CGRect(x: -11, y: -9, width: 11, height: 9)), with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 1.8))
        bow.stroke(Path(ellipseIn: CGRect(x: 0, y: -9, width: 11, height: 9)), with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 1.8))
        if o >= 0 && o < 2.0 {
            let b = min(o / 1.4, 1)
            for n in 0..<9 {
                let a = Double(n) / 9 * 2 * .pi - .pi / 2 + sin(Double(n)) * 0.2
                let rr = 14 + 46 * b + Double(n % 3) * 8
                let sp = pt(cos(a) * rr * 1.1, -26 + sin(a) * rr)
                var sk = c; sk.opacity = max(0, 1 - b)
                var st = Path()
                st.move(to: pt(sp.x - 4, sp.y)); st.addLine(to: pt(sp.x + 4, sp.y)); st.move(to: pt(sp.x, sp.y - 4)); st.addLine(to: pt(sp.x, sp.y + 4))
                sk.stroke(st, with: .color(.white), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
        }
    }

    private func tree(_ ctx: inout GraphicsContext, t: Double) {
        let sh = world.treeShake
        var c = ctx
        c.translateBy(x: world.treeX, y: world.ground)
        c.rotate(by: .radians(sin(t * 22) * 0.06 * sh))
        let ink = Color.white.opacity(0.85)
        var trunk = Path(); trunk.move(to: pt(-5, 0)); trunk.addLine(to: pt(-5, -12)); trunk.move(to: pt(5, 0)); trunk.addLine(to: pt(5, -12))
        c.stroke(trunk, with: .color(ink), style: thread)
        for (w, base) in [(40.0, -12.0), (31.0, -42.0), (22.0, -68.0)] {
            var tier = Path()
            tier.move(to: pt(-w, base))
            tier.addLine(to: pt(0, base - 38))
            tier.addLine(to: pt(w, base))
            for k in 0..<4 { tier.addQuadCurve(to: pt(w - Double(k + 1) * w / 2, base), control: pt(w - Double(k) * w / 2 - w / 4, base + 6)) }
            c.fill(tier, with: .color(red)); c.stroke(tier, with: .color(ink), style: thread)
        }
        let spots: [(Double, Double)] = [(-12, -28), (13, -22), (-6, -54), (11, -50), (0, -80)]
        for k in 0..<min(world.ornaments, spots.count) {
            let born = 3.2 + 1.5 * Double(k)
            let sc = min(1, max(0, (t - born) / 0.3))
            let swing = sin(t * 4 + Double(k)) * (1 + 6 * sh)
            let o = Path(ellipseIn: CGRect(x: spots[k].0 + swing - 4.5 * sc, y: spots[k].1 - 4.5 * sc, width: 9 * sc, height: 9 * sc))
            c.fill(o, with: .color(.white.opacity(0.9)))
        }
        if world.ornaments >= 5 {
            var star = Path()
            star.move(to: pt(-6, -112)); star.addLine(to: pt(6, -112)); star.move(to: pt(0, -118)); star.addLine(to: pt(0, -106))
            star.move(to: pt(-4, -116)); star.addLine(to: pt(4, -108)); star.move(to: pt(4, -116)); star.addLine(to: pt(-4, -108))
            c.stroke(star, with: .color(.white), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }

    private func plate(_ ctx: inout GraphicsContext, t: Double) {
        let x = world.plateX, g = world.ground
        let e = t - world.eatStart
        let flying = e >= 0 && e < 0.5 && !world.eatCounted
        let n = world.cookiesLeft - (flying ? 1 : 0)
        let pl = Path(ellipseIn: CGRect(x: x - 42, y: g - 7, width: 84, height: 13))
        ctx.fill(pl, with: .color(red)); ctx.stroke(pl, with: .color(.white.opacity(0.85)), style: thread)
        func cookie(_ c: CGPoint) {
            let ck = Path(ellipseIn: CGRect(x: c.x - 9, y: c.y - 9, width: 18, height: 18))
            ctx.fill(ck, with: .color(red)); ctx.stroke(ck, with: .color(.white.opacity(0.9)), style: thread)
            for d in [(-3.0, -2.0), (3.0, 2.0), (1.0, -4.0)] { ctx.fill(Path(ellipseIn: CGRect(x: c.x + d.0 - 1.2, y: c.y + d.1 - 1.2, width: 2.4, height: 2.4)), with: .color(.white)) }
        }
        for i in 0..<max(n, 0) { cookie(pt(x - 22 + Double(i) * 22, g - 12)) }
        if flying, let d = world.pups.first {
            let p = ease(e / 0.5), from = pt(x - 22 + Double(world.cookiesLeft - 1) * 22, g - 12), to = pt(d.x + 24, g - 46 * d.scale)
            cookie(pt(from.x + (to.x - from.x) * p, from.y + (to.y - from.y) * p - sin(p * .pi) * 22))
        }
    }

    private func snow(_ ctx: inout GraphicsContext, W: Double, t: Double) {
        for i in 0..<14 {
            let x = Double(i) * W / 14 + 10 + sin(t * 0.8 + Double(i)) * 8
            let y = (t * 16 + Double(i) * 37).truncatingRemainder(dividingBy: 150)
            var f = Path()
            for a in [0.0, 60, 120] {
                let r = a * .pi / 180
                f.move(to: pt(x - cos(r) * 3.5, y - sin(r) * 3.5)); f.addLine(to: pt(x + cos(r) * 3.5, y + sin(r) * 3.5))
            }
            var c = ctx; c.opacity = 0.7
            c.stroke(f, with: .color(.white), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }
    }

    private func zzz(_ ctx: inout GraphicsContext, x: Double, t: Double) {
        for i in 0..<3 {
            let p = (t * 0.6 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            var c = ctx; c.opacity = 1 - p
            c.draw(Text("z").font(Theme.font(CGFloat(10 + p * 8), .heavy)).foregroundStyle(.white), at: CGPoint(x: x + p * 16, y: 92 - p * 32))
        }
    }

    private func bubble(_ ctx: inout GraphicsContext, x: Double, t: Double) {
        var c = ctx; c.opacity = 0.7 + 0.3 * sin(t * 4)
        c.stroke(Path(ellipseIn: CGRect(x: x + 12, y: 96, width: 4, height: 4)), with: .color(.white), style: StrokeStyle(lineWidth: 1.4))
        c.stroke(Path(ellipseIn: CGRect(x: x + 18, y: 86, width: 6, height: 6)), with: .color(.white), style: StrokeStyle(lineWidth: 1.4))
        let b = Path(ellipseIn: CGRect(x: x + 20, y: 52, width: 34, height: 28))
        c.fill(b, with: .color(red)); c.stroke(b, with: .color(.white), style: StrokeStyle(lineWidth: 1.8))
        ballGlyph(&c, at: pt(x + 37, 66), r: 7)
    }

    // MARK: the dog (front-facing and fluffy, drawn in thin loose strokes)

    private func dog(_ ctx: inout GraphicsContext, _ p: DogWorld.Pup, t: Double) {
        var c = ctx
        let ink = Color.white.opacity(0.82)
        let petting = t < p.petUntil
        let roll = petting ? ease((t - p.petStart) / 0.3) * ease((p.petUntil - t) / 0.3) : 0     // 1 = lying on its back
        let sq = p.squash + (petting ? 0.03 * sin(t * 14) : 0)
        c.translateBy(x: p.x, y: world.ground - p.hop - 12 * roll * p.scale)
        c.translateBy(x: 0, y: -44 * p.scale)
        c.rotate(by: .radians(p.tilt + .pi * roll + (petting ? sin(t * 15) * (0.05 + 0.1 * roll) : 0)))
        c.translateBy(x: 0, y: 44 * p.scale)
        c.scaleBy(x: p.scale * (1 + sq * 0.6), y: p.scale * (1 - sq))
        let st = StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round)
        let thin = StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)
        let rough = StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round, dash: [17, 2.6, 8, 2.2])   // broken, crayon-like fur line
        func fillStroke(_ g: inout GraphicsContext, _ path: Path, _ s: StrokeStyle) {
            g.fill(path, with: .color(red)); g.stroke(path, with: .color(ink), style: s)
        }

        // tail tuft, wagging
        var tl = c
        tl.translateBy(x: 26, y: -16); tl.rotate(by: .radians((petting || p.mouth > 0 ? sin(t * 12) * 0.35 : sin(t * 3) * 0.1))); tl.translateBy(x: -26, y: 16)
        var tail = Path(); tail.move(to: pt(26, -16)); tail.addCurve(to: pt(42, -36), control1: pt(40, -14), control2: pt(47, -26))
        tl.stroke(tail, with: .color(ink), style: st)
        tl.stroke(Path(ellipseIn: CGRect(x: 38, y: -42, width: 8, height: 8)), with: .color(ink), style: thin)

        // body
        var body = Path()
        body.move(to: pt(-23, -50))
        body.addCurve(to: pt(-27, -3), control1: pt(-33, -38), control2: pt(-31, -16))
        body.addLine(to: pt(27, -3))
        body.addCurve(to: pt(23, -50), control1: pt(31, -16), control2: pt(33, -38))
        body.closeSubpath()
        c.fill(body, with: .color(red))
        var sides = Path()
        sides.move(to: pt(-23, -50)); sides.addCurve(to: pt(-27, -10), control1: pt(-33, -38), control2: pt(-31, -20))
        sides.move(to: pt(23, -50)); sides.addCurve(to: pt(27, -10), control1: pt(33, -38), control2: pt(31, -20))
        sides.move(to: pt(-7, -36)); sides.addLine(to: pt(-8, -11))
        sides.move(to: pt(7, -36)); sides.addLine(to: pt(8, -11))
        for (a, b) in [(-30.0, -24.0), (-31.0, -16.0), (30.0, -24.0), (31.0, -16.0)] { sides.move(to: pt(a, b)); sides.addLine(to: pt(a + (a < 0 ? -3 : 3), b + 4)) }
        c.stroke(sides, with: .color(ink), style: rough)
        for px in [-27.0, 6.0] {
            let paw = Path(ellipseIn: CGRect(x: px, y: -9, width: 21, height: 9))
            fillStroke(&c, paw, st)
            var toes = Path(); toes.move(to: pt(px + 7, -9)); toes.addLine(to: pt(px + 7, -5)); toes.move(to: pt(px + 14, -9)); toes.addLine(to: pt(px + 14, -5))
            c.stroke(toes, with: .color(ink), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }

        // head, hinged at the neck
        var h = c
        h.translateBy(x: 0, y: -46)
        h.rotate(by: .radians(p.sleeping ? 0.2 : sin(t * 2.4 + p.x * 0.01) * 0.02))
        if p.sleeping { h.translateBy(x: 0, y: 5) }
        h.translateBy(x: 0, y: 46)

        var ears = Path()
        for sgn in [-1.0, 1.0] {
            ears.move(to: pt(sgn * 28, -72)); ears.addCurve(to: pt(sgn * 37, -40), control1: pt(sgn * 40, -66), control2: pt(sgn * 40, -52))
            ears.move(to: pt(sgn * 24, -78)); ears.addCurve(to: pt(sgn * 31, -47), control1: pt(sgn * 34, -72), control2: pt(sgn * 34, -58))
            ears.move(to: pt(sgn * 33, -58)); ears.addLine(to: pt(sgn * 35, -49))
        }
        h.stroke(ears, with: .color(ink), style: rough)

        var head = Path()
        head.move(to: pt(-29, -64))
        head.addCurve(to: pt(29, -64), control1: pt(-27, -96), control2: pt(27, -96))
        head.addCurve(to: pt(24, -44), control1: pt(32, -56), control2: pt(30, -48))
        head.addQuadCurve(to: pt(8, -41), control: pt(17, -34))
        head.addQuadCurve(to: pt(-8, -41), control: pt(0, -33))
        head.addQuadCurve(to: pt(-24, -44), control: pt(-17, -34))
        head.addCurve(to: pt(-29, -64), control1: pt(-30, -48), control2: pt(-32, -56))
        h.fill(head, with: .color(red)); h.stroke(head, with: .color(ink), style: rough)
        var cheeks = Path()
        for sgn in [-1.0, 1.0] { for y in [-66.0, -58.0, -50.0] { cheeks.move(to: pt(sgn * 29, y)); cheeks.addLine(to: pt(sgn * 34.5, y + 2.5)) } }
        h.stroke(cheeks, with: .color(ink), style: thin)
        var fringe = Path()
        for fx in [-9.0, 0.0, 9.0] { fringe.move(to: pt(fx, fx == 0 ? -91 : -88)); fringe.addLine(to: pt(fx * 1.2, -83)) }
        h.stroke(fringe, with: .color(ink), style: thin)

        // face
        let lx = p.look * 4.5
        let happy = petting || p.mouth > 0
        let blink = ((t * 0.33 + p.x * 0.013).truncatingRemainder(dividingBy: 1)) < 0.04
        for ex in [-11.0, 11.0] {
            if p.sleeping {
                var e = Path(); e.move(to: pt(ex + lx - 3.5, -62)); e.addQuadCurve(to: pt(ex + lx + 3.5, -62), control: pt(ex + lx, -58.5))
                h.stroke(e, with: .color(ink), style: thin)
            } else if petting {
                var e = Path(); e.move(to: pt(ex + lx - 3.5, -60)); e.addQuadCurve(to: pt(ex + lx + 3.5, -60), control: pt(ex + lx, -66))
                h.stroke(e, with: .color(ink), style: thin)
            } else if blink {
                var e = Path(); e.move(to: pt(ex + lx - 3, -62)); e.addLine(to: pt(ex + lx + 3, -62))
                h.stroke(e, with: .color(ink), style: thin)
            } else {
                h.fill(Path(ellipseIn: CGRect(x: ex + lx - 2.8, y: -65.5, width: 5.6, height: 6.5)), with: .color(ink))
            }
        }
        let nx = lx * 1.3
        h.fill(Path(ellipseIn: CGRect(x: nx - 6, y: -58, width: 12, height: 8.5)), with: .color(ink))
        var mouth = Path()
        mouth.move(to: pt(nx, -50.5)); mouth.addLine(to: pt(nx, -48.5))
        mouth.move(to: pt(nx - 6, -49)); mouth.addQuadCurve(to: pt(nx, -48.5), control: pt(nx - 3, -45))
        mouth.move(to: pt(nx, -48.5)); mouth.addQuadCurve(to: pt(nx + 6, -49), control: pt(nx + 3, -45))
        h.stroke(mouth, with: .color(ink), style: thin)
        if happy && !p.sleeping {
            let tongue = Path(roundedRect: CGRect(x: nx - 3, y: -47, width: 6, height: 7 + CGFloat(sin(t * 10)) * 1.2), cornerRadius: 3)
            fillStroke(&h, tongue, StrokeStyle(lineWidth: 1.8, lineCap: .round))
        }

        // accessories
        switch p.style {
        case .bow:
            var k = Path()
            k.move(to: pt(-2, -91)); k.addLine(to: pt(-6, -101)); k.move(to: pt(2, -91)); k.addLine(to: pt(6, -101))
            h.stroke(k, with: .color(ink), style: thin)
            h.stroke(Path(ellipseIn: CGRect(x: -12, y: -106, width: 10, height: 7)), with: .color(ink), style: thin)
            h.stroke(Path(ellipseIn: CGRect(x: 2, y: -106, width: 10, height: 7)), with: .color(ink), style: thin)
        case .santa:
            var hat = Path()
            hat.move(to: pt(-26, -79)); hat.addQuadCurve(to: pt(18, -112), control: pt(-18, -110))
            hat.addQuadCurve(to: pt(28, -80), control: pt(30, -102))
            hat.closeSubpath()
            fillStroke(&h, hat, st)
            fillStroke(&h, Path(roundedRect: CGRect(x: -30, y: -85, width: 60, height: 9), cornerRadius: 4.5), st)
            fillStroke(&h, Path(ellipseIn: CGRect(x: 12, y: -120, width: 11, height: 11)), st)
        case .pigtails:
            for sx in [-37.0, 37.0] {
                h.stroke(Path(ellipseIn: CGRect(x: sx - 3, y: -52, width: 6, height: 6)), with: .color(ink), style: thin)
            }
        case .plain: break
        }
        // carried item
        switch p.carry {
        case .ball: ballGlyph(&h, at: pt(p.look * 24, -47), r: 6.5)
        case .gift:
            var g = h; g.translateBy(x: p.look * 27, y: -40); g.scaleBy(x: 0.5, y: 0.5)
            let box = Path(roundedRect: CGRect(x: -14, y: -24, width: 28, height: 24), cornerRadius: 3)
            fillStroke(&g, box, StrokeStyle(lineWidth: 3.6, lineCap: .round))
            var r = Path(); r.move(to: pt(0, -24)); r.addLine(to: pt(0, 0)); r.move(to: pt(-14, -14)); r.addLine(to: pt(14, -14))
            g.stroke(r, with: .color(ink), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        case .none: break
        }

        // name tag, stitched under a friend
        if let name = p.name, p.nameAlpha > 0 {
            var n = ctx; n.opacity = p.nameAlpha
            n.draw(Text(name).font(Theme.font(14, .heavy)).foregroundStyle(.white), at: CGPoint(x: p.x, y: world.ground + 16))
        }
    }
}

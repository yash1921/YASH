import SwiftUI

/// The first-screen illustration, from the supplied drawing: one loose line (white), a tree, a sprout and a Shih Tzu on a lead.
/// The line draws itself, the dog trots in and bobs, and tapping the dog makes it hop and send up little hearts.
struct ArtScene: View {
    var start: Date?
    @State private var tapAt: Date?

    private let ratio: CGFloat = 510.0 / 1774.0
    private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private func ease(_ x: Double) -> Double { let c = clamp(x); return c * c * (3 - 2 * c) }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = w * ratio
            TimelineView(.animation) { tl in
                let t: Double = start == nil ? 0 : max(0, tl.date.timeIntervalSince(start ?? tl.date) - 0.2)
                let draw = ease(t / 3.4)
                let arrive = ease(t / 2.8)
                let walking = t < 2.8
                let hop: CGFloat = {
                    guard let a = tapAt else { return 0 }
                    let u = tl.date.timeIntervalSince(a) / 0.55
                    return u > 0 && u < 1 ? CGFloat(sin(.pi * u)) * h * 0.09 : 0
                }()
                let bob: CGFloat = walking ? CGFloat(abs(sin(t * 9))) * h * 0.02 : CGFloat(sin(t * 2.2)) * h * 0.004
                let tilt: Double = walking ? sin(t * 9) * 1.2 : sin(t * 1.7) * 0.9
                ZStack(alignment: .topLeading) {
                    Image("YashArtBase").resizable().frame(width: w, height: h)
                        .mask(alignment: .leading) {
                            LinearGradient(stops: [.init(color: .white, location: 0), .init(color: .white, location: max(0, draw - 0.08)), .init(color: .clear, location: min(1, draw + 0.02))],
                                           startPoint: .leading, endPoint: .trailing)
                                .frame(width: w * (draw < 1 ? 1 : 1.2), height: h)
                                .opacity(draw <= 0 ? 0 : 1)
                        }
                    Image("YashArtDog").resizable().frame(width: w, height: h)
                        .rotationEffect(.degrees(tilt), anchor: UnitPoint(x: 0.72, y: 0.95))
                        .offset(x: -(1 - arrive) * w * 0.22, y: -bob - hop)
                        .opacity(clamp(t / 0.5))
                    if let a = tapAt {
                        let u = tl.date.timeIntervalSince(a)
                        ForEach(0..<3, id: \.self) { i in
                            let p = clamp((u - Double(i) * 0.12) / 1.1)
                            if p > 0 && p < 1 {
                                Image(systemName: "heart.fill").font(.system(size: 13 + CGFloat(i) * 3))
                                    .foregroundStyle(.white).opacity(1 - p)
                                    .position(x: w * (0.70 + 0.03 * CGFloat(i)) + CGFloat(sin(p * 6 + Double(i))) * 10, y: h * 0.30 - CGFloat(p) * h * 0.4)
                            }
                        }
                    }
                }
                .frame(width: w, height: h)
                .contentShape(Rectangle())
                .onTapGesture { location in
                    guard location.x > w * 0.5 && location.x < w * 0.83 else { return }
                    Haptic.tap(); tapAt = Date()
                }
            }
            .frame(width: w, height: h)
            .position(x: w / 2, y: g.size.height - h / 2)
        }
        .accessibilityHidden(true)
    }
}

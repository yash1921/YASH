import SwiftUI

/// A tiny burst of sparkles around whatever it is laid over. Change `trigger` to fire it.
struct SparkleBurst: View {
    let trigger: Int
    var tint: Color = .white
    var scale: CGFloat = 1
    var ring = false
    @State private var t: CGFloat = 1

    var body: some View {
        ZStack {
            if ring {
                Circle().strokeBorder(.white.opacity(0.7), lineWidth: 2.5 * (1 - t) + 0.5)
                    .frame(width: 70 * scale * t + 4, height: 70 * scale * t + 4)
                    .opacity(t >= 1 ? 0 : Double(1 - t))
            }
            ForEach(0..<(ring ? 12 : 8), id: \.self) { i in
                let angle = Double(i) / Double(ring ? 12 : 8) * 2 * .pi + 0.3
                let far: CGFloat = (i % 2 == 0 ? 48 : 36) * scale
                Image(systemName: i % 2 == 0 ? "sparkle" : "circle.fill")
                    .font(.system(size: (i % 2 == 0 ? 18 : 6) * scale, weight: .bold))
                    .foregroundStyle(i % 3 == 0 ? Color.white : tint)
                    .scaleEffect(0.4 + 0.9 * sin(t * .pi))
                    .offset(x: cos(angle) * far * t, y: sin(angle) * far * t)
                    .opacity(t >= 1 ? 0 : Double(1 - t * t))
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, _ in
            t = 0
            withAnimation(.easeOut(duration: ring ? 0.9 : 0.6)) { t = 1 }
        }
    }
}

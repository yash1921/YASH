import SwiftUI

struct GuideItem { var symbol: String; var title: String; var gist: String; var seconds: Double }

/// A list of the steps in a guided session, at a glance. Tap one to jump to it.
struct GuideList: View {
    var items: [GuideItem]
    var current: Int?
    var plain = false                 // a quiet numbered list instead of cards
    var pick: (Int) -> Void

    var body: some View {
        if plain { plainList } else { cards }
    }

    private var plainList: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, e in
                let on = current == i
                Button { Haptic.tap(); pick(i) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text(String(format: "%02d", i + 1)).font(Theme.font(14, .semibold)).foregroundStyle(.white.opacity(0.5)).frame(width: 24, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.title).font(Theme.font(18, .bold)).foregroundStyle(on ? Color(hex: 0xFFD84D) : .white)
                            Text(e.gist).font(Theme.font(14, .medium)).foregroundStyle(.white.opacity(0.7))
                        }
                        Spacer(minLength: 8)
                        Text("\(Int(e.seconds))s").font(Theme.font(14, .semibold)).foregroundStyle(.white.opacity(0.55))
                    }
                    .padding(.vertical, 13).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if i < items.count - 1 { Rectangle().fill(.white.opacity(0.16)).frame(height: 1) }
            }
        }
    }

    private var cards: some View {
        VStack(spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, e in
                let on = current == i
                Button { Haptic.tap(); pick(i) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: e.symbol).font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(on ? Theme.onAccent : .white).frame(width: 42, height: 42)
                            .background(on ? Color.white : Color.white.opacity(0.16), in: Circle())
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(i + 1). \(e.title)").font(Theme.font(16, .heavy)).foregroundStyle(.white)
                            Text(e.gist).font(Theme.font(13, .medium)).foregroundStyle(.white.opacity(0.8)).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Text("\(Int(e.seconds)) s").font(Theme.font(13, .bold)).foregroundStyle(.white.opacity(0.75))
                    }
                    .padding(.horizontal, 12).frame(height: 62).frame(maxWidth: .infinity, alignment: .leading)
                    .background(on ? Color.white.opacity(0.22) : Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(on ? 0.8 : 0), lineWidth: 1.5))
                }.buttonStyle(.plain)
            }
        }
    }
}

struct GuideProgress: View {
    var fraction: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.2))
                Capsule().fill(LinearGradient(colors: [Color(hex: 0xFFD84D), .orange], startPoint: .leading, endPoint: .trailing))
                    .frame(width: g.size.width * min(1, max(0, fraction)))
                    .shadow(color: Color(hex: 0xFFD84D).opacity(0.6), radius: 4)
            }
        }.frame(height: 8)
    }
}

import WidgetKit
import SwiftUI

struct Entry: TimelineEntry {
    let date: Date
    let snap: WidgetSnapshot
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), snap: .sample) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: Date(), snap: context.isPreview ? .sample : (WidgetSnapshot.load() ?? .sample)))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let snap = WidgetSnapshot.load() ?? WidgetSnapshot(updated: Date(), streak: 0, habits: [], tasks: [])
        let cal = Calendar.current
        let now = Date()
        // One entry now, one at each coming half hour: "NOW" changes as timed tasks come due,
        // the nudge wording changes through the day, and a stale "today" never lingers after midnight.
        var dates = [now]
        // Every 5 minutes for the next 3 hours (the snow drifts to new places each time), then every half hour.
        var t = now.addingTimeInterval(300)
        for i in 0..<36 { dates.append(t); t = t.addingTimeInterval(i < 35 ? 300 : 1800) }
        for _ in 0..<42 { dates.append(t); t = t.addingTimeInterval(1800) }
        // plus the exact minute of each timed task
        for task in snap.tasks where !task.done {
            if let m = task.minutes, let d = cal.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: now), d > now { dates.append(d) }
        }
        completion(Timeline(entries: dates.sorted().map { Entry(date: $0, snap: snap) }, policy: .atEnd))
    }
}

private let brand = Color(red: 0.76, green: 0.26, blue: 0.20)     // the app's red
private let deep = brand
private let yellow = Color(red: 1.0, green: 0.85, blue: 0.30)
private let orange = Color(red: 1.0, green: 0.60, blue: 0.20)

/// What the nudge says, by time of day. Kept short, warm and a little pushy.
private func nudge(streak: Int, hour: Int) -> (title: String, line: String) {
    let at = streak > 1 ? "Your \(streak)-day streak" : "Your streak"
    switch hour {
    case ..<5:  return ("Still up?", "Open YASH before you sleep.")
    case 5..<12: return ("Good morning, Yash", "Your morning ritual is waiting.")
    case 12..<17: return ("You haven't opened YASH", "The day is moving. Start now.")
    case 17..<21: return ("\(at) is on the line", "Open YASH and tick one thing.")
    default:    return ("Last call, Yash", "\(at) ends at midnight.")
    }
}

struct YASHWidgetView: View {
    @Environment(\.widgetFamily) private var envFamily
    let entry: Entry
    var familyOverride: WidgetFamily? = nil      // only for the DEBUG preview screen
    private var family: WidgetFamily { familyOverride ?? envFamily }
    private var s: WidgetSnapshot { entry.snap }
    private var hour: Int { Calendar.current.component(.hour, from: entry.date) }
    private var wide: Bool { family == .systemMedium }
    /// Never opened today. This also covers the very first run, before the app has written anything.
    private var needsOpen: Bool { !(s.lastOpened.map { Calendar.current.isDate($0, inSameDayAs: entry.date) } ?? false) }
    private var fresh: Bool { Calendar.current.isDate(s.updated, inSameDayAs: entry.date) }
    private var habits: [WidgetSnapshot.Item] { fresh ? s.habits : [] }
    private var tasks: [WidgetSnapshot.Item] { fresh ? s.tasks : [] }
    private var focus: WidgetSnapshot.Focus { WidgetSnapshot(updated: s.updated, streak: s.streak, habits: habits, tasks: tasks).focus(at: entry.date) }

    var body: some View {
        Group { if needsOpen { nudgeView } else { dayView } }
            .foregroundStyle(.white)
            .widgetURL(URL(string: "yash://open"))
            .containerBackground(for: .widget) { Background(date: entry.date) }
    }

    // MARK: Nudge: "you haven't opened YASH yet"

    private var nudgeView: some View {
        let n = nudge(streak: s.streak, hour: hour)
        return HStack(spacing: 12) {
            if wide { flame(size: 62) }
            VStack(alignment: .leading, spacing: 5) {
                logo(14)
                Text(n.title).font(.system(size: wide ? 19 : 15, weight: .heavy, design: .rounded))
                    .lineLimit(2).minimumScaleFactor(0.8)
                Text(n.line).font(.system(size: wide ? 13 : 11, weight: .semibold, design: .rounded)).opacity(0.88).lineLimit(2)
                Spacer(minLength: 0)
                dayBar
                HStack(spacing: 4) { Text("Open YASH"); Image(systemName: "arrow.right") }
                    .font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(brand)
                    .padding(.horizontal, 11).padding(.vertical, 5).background(.white, in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// A bar that really moves on the home screen: the day running out, drawn by the system from the clock.
    private var dayBar: some View {
        let cal = Calendar.current
        let start = cal.startOfDay(for: entry.date)
        let end = cal.date(byAdding: .day, value: 1, to: start) ?? entry.date.addingTimeInterval(86400)
        return ProgressView(timerInterval: start...end, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
            .progressViewStyle(.linear).tint(yellow).frame(height: 6)
    }

    // MARK: Opened today

    private var dayView: some View {
        let f = focus
        return Group {
            if wide {
                HStack(alignment: .center, spacing: 14) {
                    ring(size: 78)
                    VStack(alignment: .leading, spacing: 7) {
                        header
                        focusBlock(f, big: false)
                        Spacer(minLength: 0)
                        segments
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    header
                    Spacer(minLength: 0)
                    focusBlock(f, big: true)
                    segments
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            logo(11)
            Spacer(minLength: 0)
            Image(systemName: "flame.fill").font(.system(size: 11))
                .foregroundStyle(LinearGradient(colors: [yellow, orange], startPoint: .top, endPoint: .bottom))
            Text("\(s.streak)").font(.system(size: 13, weight: .heavy, design: .rounded)).contentTransition(.numericText())
        }
    }

    private func focusBlock(_ f: WidgetSnapshot.Focus, big: Bool) -> some View {
        let label: String = { switch f.kind { case .now: "NOW"; case .next: "NEXT"; case .slot: "THIS \(f.detail.uppercased())"; case .anytime: "TO DO"; case .allDone: "" } }()
        return VStack(alignment: .leading, spacing: 2) {
            if f.kind == .allDone {
                HStack(spacing: 5) { Image(systemName: "checkmark.seal.fill").foregroundStyle(yellow); Text("All done") }
                    .font(.system(size: big ? 16 : 17, weight: .heavy, design: .rounded))
                Text(f.detail).font(.system(size: 11, weight: .semibold, design: .rounded)).opacity(0.85)
            } else {
                HStack(spacing: 5) {
                    Circle().fill(f.kind == .now ? yellow : .white.opacity(0.7)).frame(width: 6, height: 6)
                    Text(label).font(.system(size: 9.5, weight: .heavy, design: .rounded)).tracking(0.8).opacity(0.85)
                    if f.kind == .now || f.kind == .next {
                        Text(f.detail).font(.system(size: 9.5, weight: .heavy, design: .rounded)).foregroundStyle(yellow)
                    }
                    if f.kind == .next, let m = f.minutes,
                       let due = Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: entry.date), due > entry.date {
                        // live: the system keeps this counting down without waking the app
                        Text(timerInterval: entry.date...due, countsDown: true, showsHours: false)
                            .font(.system(size: 9.5, weight: .heavy, design: .rounded)).monospacedDigit().opacity(0.85)
                            .frame(maxWidth: 38, alignment: .leading)
                    }
                }
                Text(f.title).font(.system(size: big ? 15 : 16, weight: .heavy, design: .rounded)).lineLimit(2).minimumScaleFactor(0.85)
            }
        }
    }

    /// One pill per habit: filled yellow when done. Falls back to tasks when no habits are planned today.
    private var segments: some View {
        let items = habits.isEmpty ? tasks : habits
        let done = items.filter(\.done).count
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 3) {
                ForEach(Array(items.prefix(10).enumerated()), id: \.offset) { _, it in
                    Capsule()
                        .fill(it.done ? AnyShapeStyle(LinearGradient(colors: [yellow, orange], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(.white.opacity(0.22)))
                        .frame(height: 7)
                        .shadow(color: it.done ? yellow.opacity(0.7) : .clear, radius: 3)
                }
                if items.isEmpty { Capsule().fill(.white.opacity(0.22)).frame(height: 7) }
            }
            Text(items.isEmpty ? "Nothing planned today" : "\(done) of \(items.count) \(habits.isEmpty ? "tasks" : "habits")")
                .font(.system(size: 10, weight: .bold, design: .rounded)).opacity(0.85)
        }
    }

    private func ring(size: CGFloat) -> some View {
        let items = habits.isEmpty ? tasks : habits
        let frac = items.isEmpty ? 0 : Double(items.filter(\.done).count) / Double(items.count)
        return ZStack {
            Circle().stroke(.white.opacity(0.2), lineWidth: 9)
            Circle().trim(from: 0, to: max(frac, 0.001))
                .stroke(AngularGradient(colors: [orange, yellow], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(frac, 0.05))),
                        style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90)).shadow(color: yellow.opacity(0.5), radius: 4)
            VStack(spacing: -1) {
                Text("\(Int((frac * 100).rounded()))").font(.system(size: 22, weight: .heavy, design: .rounded))
                Text("%").font(.system(size: 9, weight: .heavy, design: .rounded)).opacity(0.8)
            }
        }
        .frame(width: size, height: size)
    }

    private func logo(_ h: CGFloat) -> some View {
        Image("YashLogo").renderingMode(.template).resizable().scaledToFit().frame(height: h).foregroundStyle(.white)
    }

    private func flame(size: CGFloat) -> some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [yellow.opacity(0.5), .clear], center: .center, startRadius: 0, endRadius: size * 0.75))
                .frame(width: size * 1.5, height: size * 1.5)
            Circle().fill(.white.opacity(0.18)).frame(width: size, height: size)
            Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1.5).frame(width: size, height: size)
            Image(systemName: "flame.fill").font(.system(size: size * 0.5))
                .foregroundStyle(LinearGradient(colors: [yellow, orange], startPoint: .top, endPoint: .bottom))
        }
        .frame(width: size, height: size)
    }
}

/// The app's red with snow on it. A widget cannot animate on its own, so each timeline entry
/// draws the flakes somewhere new, and they drift as the entries change.
struct Background: View {
    var date: Date
    var body: some View {
        let seed = UInt64(max(0, date.timeIntervalSince1970 / 300))
        ZStack {
            brand
            GeometryReader { geo in
                ForEach(0..<26, id: \.self) { i in
                    let r = Self.rand(seed, i)
                    let size = 1.8 + r.2 * 3.6
                    Circle().fill(.white.opacity(0.25 + 0.55 * r.2))
                        .frame(width: size, height: size)
                        .shadow(color: .white.opacity(0.6), radius: size > 3.5 ? 2 : 0)
                        .position(x: r.0 * geo.size.width, y: r.1 * geo.size.height)
                }
            }
        }
    }
    /// Small repeatable pseudo-random numbers (0...1) from a seed and a flake number.
    static func rand(_ seed: UInt64, _ i: Int) -> (Double, Double, Double) {
        func h(_ x: UInt64) -> Double {
            var z = x &+ 0x9E3779B97F4A7C15
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return Double((z ^ (z >> 31)) % 10_000) / 10_000
        }
        let k = seed &* 1315423911 &+ UInt64(i) &* 2654435761
        return (h(k), h(k &+ 1), h(k &+ 2))
    }
}

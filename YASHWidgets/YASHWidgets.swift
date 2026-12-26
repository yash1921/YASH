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
        // One entry now and one at each coming hour, so the nudge changes wording through the day
        // and a stale "today" never lingers after midnight.
        var dates = [now]
        var t = cal.nextDate(after: now, matching: DateComponents(minute: 0), matchingPolicy: .nextTime) ?? now.addingTimeInterval(3600)
        for _ in 0..<24 { dates.append(t); t = t.addingTimeInterval(3600) }
        completion(Timeline(entries: dates.map { Entry(date: $0, snap: snap) }, policy: .atEnd))
    }
}

private let brand = Color(red: 0.76, green: 0.26, blue: 0.20)
private let deep = Color(red: 0.50, green: 0.14, blue: 0.12)
private let yellow = Color(red: 1.0, green: 0.85, blue: 0.30)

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
    @Environment(\.widgetFamily) private var family
    let entry: Entry
    private var s: WidgetSnapshot { entry.snap }
    private var hour: Int { Calendar.current.component(.hour, from: entry.date) }
    /// Never opened today. This also covers the very first run, before the app has written anything.
    private var needsOpen: Bool { !(s.lastOpened.map { Calendar.current.isDate($0, inSameDayAs: entry.date) } ?? false) }
    private var fresh: Bool { Calendar.current.isDate(s.updated, inSameDayAs: entry.date) }

    var body: some View {
        Group {
            if needsOpen { nudgeView }
            else if family == .systemMedium { medium }
            else { small }
        }
        .widgetURL(URL(string: "yash://open"))
        .containerBackground(for: .widget) {
            LinearGradient(colors: needsOpen ? [Color(red: 0.86, green: 0.30, blue: 0.20), deep] : [brand, brand.opacity(0.92)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    /// The YASH wordmark, so the widget is recognisable at a glance like the app icon.
    private func logo(_ h: CGFloat) -> some View {
        Image("YashLogo").renderingMode(.template).resizable().scaledToFit().frame(height: h).foregroundStyle(.white)
    }

    // MARK: Nudge: "you haven't opened YASH yet"


    private var nudgeView: some View {
        let n = nudge(streak: s.streak, hour: hour)
        let wide = family == .systemMedium
        return HStack(spacing: 14) {
            if wide { flame(size: 74) }
            VStack(alignment: .leading, spacing: wide ? 8 : 6) {
                logo(wide ? 24 : 20)
                Text(n.title)
                    .font(.system(size: wide ? 22 : 16, weight: .heavy, design: .rounded))
                    .lineLimit(2).minimumScaleFactor(0.8)
                Text(n.line)
                    .font(.system(size: wide ? 14 : 12, weight: .semibold, design: .rounded)).opacity(0.88)
                    .lineLimit(2)
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    Text("Open YASH")
                    Image(systemName: "arrow.right")
                }
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(brand)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(.white, in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(.white)
    }

    /// A glowing flame badge, with the streak number when there is one.
    private func flame(size: CGFloat) -> some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [yellow.opacity(0.55), .clear], center: .center, startRadius: 0, endRadius: size * 0.75))
                .frame(width: size * 1.5, height: size * 1.5)
            Circle().fill(.white.opacity(0.18)).frame(width: size, height: size)
            Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1.5).frame(width: size, height: size)
            Image(systemName: "flame.fill").font(.system(size: size * 0.5))
                .foregroundStyle(LinearGradient(colors: [yellow, .orange], startPoint: .top, endPoint: .bottom))
        }
        .frame(width: size, height: size)
    }

    // MARK: Opened today

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            logo(16)
            HStack(spacing: 4) {
                Image(systemName: "flame.fill").foregroundStyle(yellow)
                Text("\(s.streak)").font(.system(size: 34, weight: .heavy, design: .rounded))
            }
            Text("day streak").font(.caption.weight(.semibold)).opacity(0.85)
            Spacer(minLength: 0)
            let total = fresh ? s.habits.count : 0
            let done = fresh ? s.habitsDone : 0
            Text(total == 0 ? "Nothing planned today" : done == total ? "All habits done" : "\(done) of \(total) habits")
                .font(.footnote.weight(.bold))
            ProgressView(value: total == 0 ? 0 : Double(done), total: Double(max(total, 1))).tint(.white)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                logo(16)
                Image(systemName: "flame.fill").foregroundStyle(yellow).font(.title3)
                Text("\(s.streak)").font(.system(size: 44, weight: .heavy, design: .rounded))
                Text("day streak").font(.caption.weight(.semibold)).opacity(0.85)
                Spacer(minLength: 0)
                Text("\(s.tasksDone) of \(s.tasks.count) tasks").font(.caption2.weight(.semibold)).opacity(0.85)
            }
            VStack(alignment: .leading, spacing: 7) {
                Text("TODAY").font(.caption2.weight(.heavy)).opacity(0.75)
                let rows = Array((s.habits + s.tasks).sorted { !$0.done && $1.done }.prefix(4))
                if rows.isEmpty { Text("Nothing planned yet.").font(.footnote.weight(.semibold)).opacity(0.9) }
                ForEach(rows) { r in
                    HStack(spacing: 7) {
                        Image(systemName: r.done ? "checkmark.circle.fill" : "circle").foregroundStyle(r.done ? yellow : .white.opacity(0.8))
                        Text(r.title).font(.footnote.weight(.semibold)).lineLimit(1).strikethrough(r.done).opacity(r.done ? 0.65 : 1)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(.white)
    }
}

struct YASHWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YASHWidget", provider: Provider()) { YASHWidgetView(entry: $0) }
            .configurationDisplayName("YASH today")
            .description("Reminds you to open YASH, then shows your streak and what is left today.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview("Nudge small", as: .systemSmall) { YASHWidget() } timeline: {
    Entry(date: Date(), snap: { var s = WidgetSnapshot.sample; s.lastOpened = nil; return s }())
}
#Preview("Nudge medium", as: .systemMedium) { YASHWidget() } timeline: {
    Entry(date: Date(), snap: { var s = WidgetSnapshot.sample; s.lastOpened = nil; return s }())
}

@main
struct YASHWidgetBundle: WidgetBundle {
    var body: some Widget { YASHWidget() }
}

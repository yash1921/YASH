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
        // Refresh at the next midnight so a stale "today" never lingers.
        let next = Calendar.current.nextDate(after: Date(), matching: DateComponents(hour: 0, minute: 5), matchingPolicy: .nextTime) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [Entry(date: Date(), snap: snap)], policy: .after(next)))
    }
}

private let brand = Color(red: 0.76, green: 0.26, blue: 0.20)
private let yellow = Color(red: 1.0, green: 0.85, blue: 0.30)

struct YASHWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry
    private var s: WidgetSnapshot { entry.snap }
    /// A snapshot written on an earlier day is shown as "not yet today".
    private var fresh: Bool { Calendar.current.isDateInToday(s.updated) }

    var body: some View {
        Group {
            switch family {
            case .systemMedium: medium
            default: small
            }
        }
        .containerBackground(brand, for: .widget)
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "flame.fill").foregroundStyle(yellow)
                Text("\(s.streak)").font(.system(size: 34, weight: .heavy, design: .rounded))
            }
            Text("day streak").font(.caption.weight(.semibold)).opacity(0.85)
            Spacer(minLength: 0)
            let total = fresh ? s.habits.count : 0
            let done = fresh ? s.habitsDone : 0
            Text(total == 0 ? "Open YASH to start today" : done == total ? "All habits done" : "\(done) of \(total) habits")
                .font(.footnote.weight(.bold))
            ProgressView(value: total == 0 ? 0 : Double(done), total: Double(max(total, 1))).tint(.white)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Image(systemName: "flame.fill").foregroundStyle(yellow).font(.title3)
                Text("\(s.streak)").font(.system(size: 44, weight: .heavy, design: .rounded))
                Text("day streak").font(.caption.weight(.semibold)).opacity(0.85)
                Spacer(minLength: 0)
                Text(fresh ? "\(s.tasksDone) of \(s.tasks.count) tasks" : "").font(.caption2.weight(.semibold)).opacity(0.85)
            }
            VStack(alignment: .leading, spacing: 7) {
                Text("TODAY").font(.caption2.weight(.heavy)).opacity(0.75)
                let rows = fresh ? Array((s.habits + s.tasks).sorted { !$0.done && $1.done }.prefix(4)) : []
                if rows.isEmpty {
                    Text("Nothing planned yet.\nOpen YASH to begin.").font(.footnote.weight(.semibold)).opacity(0.9)
                }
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
            .description("Your streak and what is left to do today.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct YASHWidgetBundle: WidgetBundle {
    var body: some Widget { YASHWidget() }
}

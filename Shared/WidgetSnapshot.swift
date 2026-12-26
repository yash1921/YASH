import Foundation

/// A small read-only picture of today, written by the app and read by the home-screen widget.
/// The widget never opens the SwiftData store; it only reads this JSON file in the App Group container.
struct WidgetSnapshot: Codable, Equatable {
    struct Item: Codable, Equatable, Identifiable {
        var id: String
        var title: String
        var done: Bool
        var minutes: Int? = nil   // a task's alarm time, minutes after midnight
        var slot: String? = nil   // a habit's time of day: morning, afternoon, evening, night
    }

    /// What to do right now, for the widget's "NOW" line.
    struct Focus: Equatable {
        enum Kind { case now, next, slot, anytime, allDone }
        var kind: Kind
        var title: String
        var detail: String
        var minutes: Int? = nil
    }

    static let groupID = "group.com.yashrawat.yash"
    static let fileName = "widget-snapshot.json"

    var updated: Date
    var lastOpened: Date? = nil   // when the app was last opened; drives the "open YASH" nudge
    var streak: Int
    var habits: [Item]      // good habits planned today
    var tasks: [Item]       // today's tasks

    var openedToday: Bool { lastOpened.map { Calendar.current.isDateInToday($0) } ?? false }

    var habitsDone: Int { habits.filter(\.done).count }
    var tasksDone: Int { tasks.filter(\.done).count }

    static func clock(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        return String(format: "%d:%02d %@", h % 12 == 0 ? 12 : h % 12, m, h < 12 ? "am" : "pm")
    }

    /// 1) a timed task that is due now (within the last hour) or coming up in the next three hours,
    /// 2) a habit for this time of day, 3) anything left, 4) all done.
    func focus(at date: Date = Date(), calendar: Calendar = .current) -> Focus {
        let nowMin = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        let timed = tasks.filter { !$0.done && $0.minutes != nil }
        if let t = timed.filter({ ($0.minutes! - nowMin) >= -60 && ($0.minutes! - nowMin) <= 180 })
            .min(by: { abs($0.minutes! - nowMin) < abs($1.minutes! - nowMin) }) {
            let diff = t.minutes! - nowMin
            return Focus(kind: diff <= 0 ? .now : .next, title: t.title, detail: Self.clock(t.minutes!), minutes: t.minutes)
        }
        let slot: String = { switch calendar.component(.hour, from: date) {
            case 5..<12: "morning"; case 12..<17: "afternoon"; case 17..<21: "evening"; default: "night" } }()
        if let h = habits.first(where: { !$0.done && $0.slot == slot }) { return Focus(kind: .slot, title: h.title, detail: slot.capitalized) }
        if let t = tasks.first(where: { !$0.done }) { return Focus(kind: .anytime, title: t.title, detail: "Today") }
        if let h = habits.first(where: { !$0.done }) { return Focus(kind: .anytime, title: h.title, detail: "Today") }
        return Focus(kind: .allDone, title: "All done", detail: "Nice work, Yash")
    }

    static let sample = WidgetSnapshot(
        updated: Date(), streak: 26,
        habits: [.init(id: "1", title: "Read 10 minutes", done: true), .init(id: "2", title: "Stretch", done: true),
                 .init(id: "3", title: "Meditate", done: false, slot: "evening"), .init(id: "4", title: "Drink water", done: false)],
        tasks: [.init(id: "a", title: "Call the bank", done: false, minutes: 15 * 60 + 30), .init(id: "b", title: "Send the invoice", done: true)])

    static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)?.appendingPathComponent(fileName)
    }

    static func load() -> WidgetSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save() {
        guard let url = Self.fileURL, let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

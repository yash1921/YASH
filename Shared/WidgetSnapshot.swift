import Foundation

/// A small read-only picture of today, written by the app and read by the home-screen widget.
/// The widget never opens the SwiftData store; it only reads this JSON file in the App Group container.
struct WidgetSnapshot: Codable, Equatable {
    struct Item: Codable, Equatable, Identifiable {
        var id: String
        var title: String
        var done: Bool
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

    static let sample = WidgetSnapshot(
        updated: Date(), streak: 26,
        habits: [.init(id: "1", title: "Read 10 minutes", done: true), .init(id: "2", title: "Stretch", done: true),
                 .init(id: "3", title: "Meditate", done: false), .init(id: "4", title: "Drink water", done: false)],
        tasks: [.init(id: "a", title: "Call the bank", done: false), .init(id: "b", title: "Send the invoice", done: true)])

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

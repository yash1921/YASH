import Foundation
import SwiftData
import UserNotifications

/// Nudges you to enter your habits. A reminder per time of day that has habits, for the next 14 days,
/// skipping today's reminder once everything in that slot is already done.
enum Reminders {
    struct Item: Equatable { var date: Date; var slot: TimeSlot }
    struct Input { var kind: HabitKind; var slot: TimeSlot; var doneToday: Bool; var plannedToday: Bool }

    /// When each slot's reminder fires (late enough in the slot that you've had the chance to do it).
    static func time(for slot: TimeSlot) -> (hour: Int, minute: Int) {
        switch slot { case .morning: (11, 30); case .afternoon: (16, 30); case .evening: (20, 30); case .night: (22, 15) }
    }

    /// Pure scheduling rule, kept separate so it can be tested.
    static func plan(_ habits: [Input], now: Date = Date(), days: Int = 12, calendar: Calendar = .current) -> [Item] {
        var slots = Set(habits.filter { $0.kind == .good }.map(\.slot))
        if habits.contains(where: { $0.kind == .bad }) { slots.insert(.night) }       // bad habits: check in last thing
        var out: [Item] = []
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { continue }
            for slot in TimeSlot.allCases where slots.contains(slot) {
                let t = time(for: slot)
                guard let fire = calendar.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: day), fire > now else { continue }
                if offset == 0 {
                    let mine = habits.filter { $0.plannedToday && ($0.kind == .bad ? slot == .night : $0.slot == slot) }
                    if !mine.isEmpty && mine.allSatisfy(\.doneToday) { continue }
                }
                out.append(Item(date: fire, slot: slot))
            }
        }
        return out
    }

    /// "Forgot to tick": habits due today that are still open, in your own order.
    static func forgotten(_ habits: [(name: String, planned: Bool, done: Bool)]) -> [String] {
        habits.filter { $0.planned && !$0.done }.map(\.name)
    }

    static func forgottenText(_ names: [String]) -> String {
        switch names.count {
        case 0: return ""
        case 1: return "Yash, you forgot to tick \(names[0]). Did you do it?"
        case 2, 3: return "Yash, you haven't ticked \(names.dropLast().joined(separator: ", ")) and \(names.last!). Did you do them?"
        default: return "Yash, you haven't ticked \(names.prefix(3).joined(separator: ", ")) and \(names.count - 3) more. Did you do them?"
        }
    }

    struct EndOfDay: Equatable { var date: Date; var body: String }
    static let endOfDayTime = (hour: 21, minute: 30)

    /// 9:30 pm. Tonight's names the habits still open (nothing if all are ticked). Later nights are a general check,
    /// replaced with the real list the next time the app opens.
    static func endOfDayPlan(forgotten names: [String], hasHabits: Bool, now: Date = Date(), days: Int = 7, calendar: Calendar = .current) -> [EndOfDay] {
        guard hasHabits else { return [] }
        return (0..<days).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let fire = calendar.date(bySettingHour: endOfDayTime.hour, minute: endOfDayTime.minute, second: 0, of: day), fire > now else { return nil }
            if offset == 0 { return names.isEmpty ? nil : EndOfDay(date: fire, body: forgottenText(names)) }
            return EndOfDay(date: fire, body: "Yash, did you tick everything today? Open YASH and check.")
        }
    }

    /// 8:00 each morning that has tasks: "It's Monday, Yash. 4 things to do today."
    struct TaskNudge: Equatable { var date: Date; var count: Int; var weekday: String }
    static func taskPlan(pendingPerDay: [Date: Int], now: Date = Date(), days: Int = 7, calendar: Calendar = .current) -> [TaskNudge] {
        (0..<days).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let fire = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day), fire > now,
                  let n = pendingPerDay[day], n > 0 else { return nil }
            let f = DateFormatter(); f.calendar = calendar; f.dateFormat = "EEEE"
            return TaskNudge(date: fire, count: n, weekday: f.string(from: day))
        }
    }

    struct Alert: Equatable { var id: UUID; var title: String; var date: Date }
    /// Alarms for tasks that have a time: only unfinished ones still in the future, soonest first.
    static func taskAlerts(_ tasks: [(id: UUID, title: String, fire: Date?, done: Bool)], now: Date = Date(), limit: Int = 20) -> [Alert] {
        tasks.compactMap { t in
            guard !t.done, let f = t.fire, f > now else { return nil }
            return Alert(id: t.id, title: t.title, date: f)
        }.sorted { $0.date < $1.date }.prefix(limit).map { $0 }
    }

    private static let prefix = "yash.reminder."
    private static let bodies: [TimeSlot: [String]] = [
        .morning: ["Yash, log your morning habits. Be honest, be proud.", "Yash, did you do the morning work? Enter it now.", "Yash, mark your morning habits before the day runs away."],
        .afternoon: ["Yash, enter your afternoon habits. Keep the squares filling.", "Yash, midday check: did you do it? Log it.", "Yash, don't let the afternoon go blank. Enter your habits."],
        .evening: ["Yash, log your evening habits. Finish strong.", "Yash, evening check-in. Did you show up? Enter it.", "Yash, close the day properly. Enter your habits."],
        .night: ["Yash, last check: enter today's habits before you sleep.", "Yash, did you do it today? Fill today's square honestly.", "Yash, end the day on the record. Log your habits."],
    ]

    static func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    /// Rebuilds the reminders from the current data. Cheap; safe to call often.
    @MainActor static func refresh(_ context: ModelContext) {
        let habits = (try? context.fetch(FetchDescriptor<Habit>())) ?? []
        let today = HabitLogic.startOfDay(Date())
        let inputs = habits.map { Input(kind: $0.kind, slot: $0.slot, doneToday: $0.isDone(today), plannedToday: HabitLogic.isPlanned($0.plan, on: today)) }
        let items = plan(inputs)
        let cal = Calendar.current
        let tasks = (try? context.fetch(FetchDescriptor<DayTask>())) ?? []
        var pending: [Date: Int] = [:]
        for t in tasks where !t.done { pending[cal.startOfDay(for: t.day), default: 0] += 1 }
        let nudges = taskPlan(pendingPerDay: pending)
        let eodOn = UserDefaults.standard.object(forKey: "yash.endOfDay") as? Bool ?? true
        let open = forgotten(habits.sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
            .map { ($0.name, HabitLogic.isPlanned($0.plan, on: today), $0.isDone(today)) })
        let eod = eodOn ? endOfDayPlan(forgotten: open, hasHabits: !habits.isEmpty) : []
        let alerts = taskAlerts(tasks.map { ($0.id, $0.title, $0.fireDate, $0.done) })
        Task {
            let center = UNUserNotificationCenter.current()
            let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: pending)
            guard !items.isEmpty || !nudges.isEmpty || !alerts.isEmpty || !eod.isEmpty else { return }
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
            for (i, n) in nudges.enumerated() {
                let c = UNMutableNotificationContent()
                c.title = "YASH"; c.sound = .default
                c.body = "It's \(n.weekday), Yash. \(n.count) thing\(n.count == 1 ? "" : "s") to do today."
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: n.date)
                try? await center.add(UNNotificationRequest(identifier: "\(prefix)task.\(i)", content: c, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }
            for (i, e) in eod.enumerated() {
                let c = UNMutableNotificationContent()
                c.title = "Anything left to tick?"; c.body = e.body; c.sound = .default
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: e.date)
                try? await center.add(UNNotificationRequest(identifier: "\(prefix)eod.\(i)", content: c, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }
            for a in alerts {
                let c = UNMutableNotificationContent()
                c.title = a.title; c.body = "Yash, it's time. " + a.date.formatted(date: .omitted, time: .shortened); c.sound = .default
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: a.date)
                try? await center.add(UNNotificationRequest(identifier: "\(prefix)at.\(a.id.uuidString)", content: c, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }
            for (i, item) in items.prefix(34).enumerated() {
                let c = UNMutableNotificationContent()
                c.title = "YASH"; c.body = bodies[item.slot]?.randomElement() ?? "Yash, enter your habits."; c.sound = .default
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
                let req = UNNotificationRequest(identifier: "\(prefix)\(i)", content: c, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
                try? await center.add(req)
            }
        }
    }
}

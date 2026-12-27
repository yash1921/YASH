import Foundation
import SwiftData

enum HabitKind: String, CaseIterable, Identifiable {
    case good, bad
    var id: String { rawValue }
    var label: String { self == .good ? "Good Habits" : "Bad Habits" }
}

enum TimeSlot: String, CaseIterable, Identifiable {
    case morning, afternoon, evening, night
    var id: String { rawValue }
    var label: String {
        switch self { case .morning: "Morning"; case .afternoon: "Afternoon"; case .evening: "Evening"; case .night: "Night" }
    }
    var symbol: String {
        switch self { case .morning: "sunrise"; case .afternoon: "sun.max"; case .evening: "sunset"; case .night: "moon.stars" }
    }
    /// Slots in display order for "now": the current slot first, then the ones coming up, wrapping around.
    static func ordered(from now: TimeSlot) -> [TimeSlot] {
        let all = allCases, i = all.firstIndex(of: now) ?? 0
        return Array(all[i...] + all[..<i])
    }
    /// The slot that matches the clock right now.
    static func current(_ date: Date = Date(), calendar: Calendar = .current) -> TimeSlot {
        switch calendar.component(.hour, from: date) {
        case 5..<12: .morning
        case 12..<17: .afternoon
        case 17..<21: .evening
        default: .night
        }
    }
}

@Model final class Habit {
    var id: UUID = UUID()
    var createdAt: Date = Date()
    var name: String = ""
    var emoji: String = "✨"
    var kindRaw: String = "good"
    var slotRaw: String = "morning"
    var colorIndex: Int = 0
    /// Weekly plan as JSON: {"2": ["Wash hair"], "3": ["Scalp massage"]} (weekday 1 = Sunday). Empty = every day.
    var planRaw: String = ""
    /// Position in your own sequence (lower = earlier). Drag habits into order from the Arrange button.
    var sortOrder: Int = 0
    @Relationship(deleteRule: .cascade, inverse: \HabitLog.habit) var logs: [HabitLog]? = []
    @Relationship(deleteRule: .cascade, inverse: \StepLog.habit) var stepLogs: [StepLog]? = []

    init(name: String, emoji: String, kind: HabitKind, slot: TimeSlot, colorIndex: Int, plan: [Int: [String]]) {
        self.name = name; self.emoji = emoji; self.kindRaw = kind.rawValue; self.slotRaw = slot.rawValue
        self.colorIndex = colorIndex
        self.plan = plan
    }

    var kind: HabitKind { get { HabitKind(rawValue: kindRaw) ?? .good } set { kindRaw = newValue.rawValue } }
    var slot: TimeSlot { get { TimeSlot(rawValue: slotRaw) ?? .morning } set { slotRaw = newValue.rawValue } }

    var plan: [Int: [String]] {
        get {
            guard let d = planRaw.data(using: .utf8), let raw = try? JSONDecoder().decode([String: [String]].self, from: d) else { return [:] }
            return Dictionary(uniqueKeysWithValues: raw.compactMap { k, v in Int(k).map { ($0, v) } })
        }
        set {
            let raw = Dictionary(uniqueKeysWithValues: newValue.map { (String($0.key), $0.value) })
            planRaw = (try? JSONEncoder().encode(raw)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
        }
    }

    /// Days marked done (for a bad habit: days resisted).
    var doneDays: Set<Date> { Set((logs ?? []).map { $0.day }) }
    func isDone(_ day: Date) -> Bool { doneDays.contains(HabitLogic.startOfDay(day)) }

    /// The big check. Marking a day done also ticks every detail planned for it; undoing clears them.
    func toggle(_ day: Date, in context: ModelContext) {
        let d = HabitLogic.startOfDay(day)
        if let existing = (logs ?? []).first(where: { $0.day == d }) {
            context.delete(existing)
            for l in (stepLogs ?? []) where l.day == d { context.delete(l) }
        } else {
            let l = HabitLog(day: d); l.habit = self; context.insert(l)
            let have = doneSteps(on: d)
            for t in HabitLogic.steps(plan, on: d) where !have.contains(t) { let sl = StepLog(day: d, title: t); sl.habit = self; context.insert(sl) }
        }
        try? context.save()
    }

    func doneSteps(on day: Date) -> Set<String> {
        let d = HabitLogic.startOfDay(day)
        return Set((stepLogs ?? []).filter { $0.day == d }.map(\.title))
    }

    /// Tick one detail of the day. When every detail is ticked the day counts as done; un-ticking one reopens it.
    func toggleStep(_ title: String, on day: Date, in context: ModelContext) {
        let d = HabitLogic.startOfDay(day)
        if let e = (stepLogs ?? []).first(where: { $0.day == d && $0.title == title }) { context.delete(e) }
        else { let sl = StepLog(day: d, title: title); sl.habit = self; context.insert(sl) }
        try? context.save()
        let all = HabitLogic.steps(plan, on: d)
        let allDone = !all.isEmpty && all.allSatisfy { doneSteps(on: d).contains($0) }
        let dayLog = (logs ?? []).first(where: { $0.day == d })
        if allDone, dayLog == nil { let l = HabitLog(day: d); l.habit = self; context.insert(l) }
        if !allDone, let dayLog { context.delete(dayLog) }
        try? context.save()
    }
}

@Model final class HabitLog {
    var day: Date = Date()
    var habit: Habit?
    init(day: Date) { self.day = day }
}

/// One ticked detail of a routine on one day (e.g. "Scalp oil" on Tuesday).
@Model final class StepLog {
    var day: Date = Date()
    var title: String = ""
    var habit: Habit?
    init(day: Date, title: String) { self.day = day; self.title = title }
}

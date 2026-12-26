import Foundation

/// Pure date and streak rules, kept free of SwiftData so they are easy to test.
enum HabitLogic {
    static func startOfDay(_ d: Date, calendar: Calendar = .current) -> Date { calendar.startOfDay(for: d) }

    /// Every day of the month containing `date` (28–31 entries).
    static func monthDays(containing date: Date, calendar: Calendar = .current) -> [Date] {
        guard let start = calendar.dateInterval(of: .month, for: date)?.start,
              let n = calendar.range(of: .day, in: .month, for: date)?.count else { return [] }
        return (0..<n).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// A habit with no plan runs every day; otherwise only on weekdays that have at least one step.
    static func isPlanned(_ plan: [Int: [String]], on date: Date, calendar: Calendar = .current) -> Bool {
        plan.isEmpty || !(plan[calendar.component(.weekday, from: date)] ?? []).isEmpty
    }

    static func steps(_ plan: [Int: [String]], on date: Date, calendar: Calendar = .current) -> [String] {
        plan[calendar.component(.weekday, from: date)] ?? []
    }

    /// Consecutive planned days done, counting back from today. Rest days are skipped, and a
    /// not-yet-done today doesn't break the streak.
    static func streak(done: Set<Date>, plan: [Int: [String]], today: Date = Date(), calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: today)
        var count = 0
        var first = true
        for _ in 0..<800 {
            if isPlanned(plan, on: day, calendar: calendar) {
                if done.contains(day) { count += 1 }
                else if first { /* today still open */ }
                else { break }
            }
            first = false
            guard let prev = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    /// Days in a row, counting back from today, on which at least one habit was done. A today that is still open
    /// doesn't break the run.
    static func overallStreak(doneSets: [Set<Date>], today: Date = Date(), calendar: Calendar = .current) -> Int {
        let all = doneSets.reduce(into: Set<Date>()) { $0.formUnion($1) }
        var day = calendar.startOfDay(for: today)
        var count = 0
        if !all.contains(day) { guard let y = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }; day = y }
        while all.contains(day) {
            count += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }
}

/// The one-line "how did yesterday go" message.
enum Yesterday {
    struct Result: Equatable { var done: Int; var total: Int }

    /// Habits that were due yesterday (existed then, and had a plan for that weekday) and how many were done.
    static func result(_ habits: [(plan: [Int: [String]], done: Set<Date>, createdAt: Date)], today: Date = Date(), calendar: Calendar = .current) -> Result {
        guard let y = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: today)) else { return Result(done: 0, total: 0) }
        let due = habits.filter { calendar.startOfDay(for: $0.createdAt) <= y && HabitLogic.isPlanned($0.plan, on: y, calendar: calendar) }
        return Result(done: due.filter { $0.done.contains(y) }.count, total: due.count)
    }

    static func message(_ r: Result, dayOfYear: Int, bad: Bool = false) -> (text: String, symbol: String)? {
        guard r.total > 0 else { return nil }
        func pick(_ a: [String]) -> String { a[dayOfYear % a.count] }
        if bad {
            if r.done == r.total { return (pick(["Yash, you held the line yesterday. Every single one. Do it again.", "Clean day yesterday, Yash. Proud of that. Repeat it."]), "shield.fill") }
            if r.done > 0 { return (pick(["You resisted \(r.done) of \(r.total) yesterday, Yash. The rest is on you today.", "\(r.done) of \(r.total) held yesterday. Hold all of them today."]), "exclamationmark.triangle.fill") }
            return (pick(["You gave in yesterday, Yash. Today you don't.", "Yesterday won. Today you take it back."]), "exclamationmark.triangle.fill")
        }
        if r.done == r.total {
            return (pick(["Yash, you did a fab job. You completed everything yesterday.", "Yash, yesterday was clean. Every habit done. Keep going.", "Everything done yesterday, Yash. That's how it's built."]), "hands.clap.fill")
        } else if r.done > 0 {
            return (pick(["Yash, you completed \(r.done) of \(r.total) yesterday. Close the gap today.", "\(r.done) of \(r.total) done yesterday, Yash. Good. Now get the rest today."]), "flame.fill")
        }
        return (pick(["Yesterday slipped by, Yash. Today is a clean square. Fill it.", "Nothing logged yesterday. That's over. Start today."]), "bolt.fill")
    }
}

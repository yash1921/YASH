import Foundation

/// The daily care sessions (eye exercises, scalp massage) and the days each was finished, for streaks.
enum CareKind: String, CaseIterable, Identifiable {
    case eyes, scalp, guasha
    var id: String { rawValue }
    var title: String { switch self { case .eyes: "Eye exercises"; case .scalp: "Scalp massage"; case .guasha: "Gua sha" } }
    var symbol: String { switch self { case .eyes: "eye"; case .scalp: "hand.raised.fingers.spread.fill"; case .guasha: "face.smiling" } }
    var minutes: Int { 5 }
    var done: String { switch self { case .eyes: "Eyes refreshed"; case .scalp: "Scalp care done"; case .guasha: "Glow session done" } }
}

enum CareLog {
    private static func key(_ k: CareKind) -> String { "yash.care." + k.rawValue }
    private static let fmt: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); return f }()

    static func days(_ k: CareKind, defaults: UserDefaults = .standard) -> Set<Date> {
        let raw = defaults.string(forKey: key(k)) ?? ""
        return Set(raw.split(separator: ",").compactMap { fmt.date(from: String($0)) }.map { Calendar.current.startOfDay(for: $0) })
    }

    static func record(_ k: CareKind, on date: Date = Date(), defaults: UserDefaults = .standard) {
        var all = days(k, defaults: defaults)
        all.insert(Calendar.current.startOfDay(for: date))
        let kept = all.sorted().suffix(800).map { fmt.string(from: $0) }
        defaults.set(kept.joined(separator: ","), forKey: key(k))
    }

    static func doneToday(_ k: CareKind, now: Date = Date()) -> Bool { days(k).contains(Calendar.current.startOfDay(for: now)) }
    static func streak(_ k: CareKind, now: Date = Date(), defaults: UserDefaults = .standard) -> Int {
        HabitLogic.overallStreak(doneSets: [days(k, defaults: defaults)], today: now)
    }
    static func total(_ k: CareKind) -> Int { days(k).count }

    /// The last seven days, oldest first, with whether each was done.
    static func week(_ k: CareKind, now: Date = Date()) -> [(day: Date, done: Bool)] {
        let cal = Calendar.current, set = days(k), today = cal.startOfDay(for: now)
        return (0..<7).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: today) }.map { ($0, set.contains($0)) }
    }

    // for Reset / Undo
    static var allKeys: [String] { CareKind.allCases.map(key) + [WaterLog.key, WaterLog.goalKey] }
}


/// Glasses of water per day, and your daily goal.
enum WaterLog {
    static let key = "yash.care.water"            // "2026-12-27=3,2026-12-26=8"
    static let goalKey = "yash.water.goal"
    static let glassML = 250
    private static let fmt: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); return f }()

    static func goal(defaults: UserDefaults = .standard) -> Int {
        let g = defaults.integer(forKey: goalKey); return g == 0 ? 8 : min(max(g, 1), 20)
    }
    static func setGoal(_ g: Int, defaults: UserDefaults = .standard) { defaults.set(min(max(g, 1), 20), forKey: goalKey) }

    private static func read(_ d: UserDefaults) -> [Date: Int] {
        var out: [Date: Int] = [:]
        for pair in (d.string(forKey: key) ?? "").split(separator: ",") {
            let kv = pair.split(separator: "=")
            if kv.count == 2, let day = fmt.date(from: String(kv[0])), let n = Int(kv[1]) { out[Calendar.current.startOfDay(for: day)] = n }
        }
        return out
    }

    static func count(on date: Date = Date(), defaults: UserDefaults = .standard) -> Int { read(defaults)[Calendar.current.startOfDay(for: date)] ?? 0 }

    static func set(_ n: Int, on date: Date = Date(), defaults: UserDefaults = .standard) {
        var all = read(defaults)
        let day = Calendar.current.startOfDay(for: date)
        if n <= 0 { all[day] = nil } else { all[day] = min(n, 40) }
        let kept = all.sorted { $0.key < $1.key }.suffix(400).map { "\(fmt.string(from: $0.key))=\($0.value)" }
        defaults.set(kept.joined(separator: ","), forKey: key)
    }

    /// Days in a row the goal was reached; today may still be open.
    static func streak(now: Date = Date(), defaults: UserDefaults = .standard) -> Int {
        let g = goal(defaults: defaults)
        let hit = Set(read(defaults).filter { $0.value >= g }.map(\.key))
        return HabitLogic.overallStreak(doneSets: [hit], today: now)
    }

    static func week(now: Date = Date(), defaults: UserDefaults = .standard) -> [(day: Date, count: Int)] {
        let cal = Calendar.current, all = read(defaults), today = cal.startOfDay(for: now)
        return (0..<7).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: today) }.map { ($0, all[$0] ?? 0) }
    }
}

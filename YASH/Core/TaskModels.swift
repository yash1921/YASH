import Foundation
import SwiftData

/// A one-off thing to do on a given day (the Kanban-style tasks tab).
@Model final class DayTask {
    var id: UUID = UUID()
    var createdAt: Date = Date()
    var title: String = ""
    var day: Date = Date()
    var done: Bool = false
    var doneAt: Date?
    var order: Int = 0
    var remindMinutes: Int?          // minutes after midnight, when this task should ring (nil = no alarm)

    init(title: String, day: Date, order: Int = 0, remindMinutes: Int? = nil) {
        self.title = title; self.day = Calendar.current.startOfDay(for: day); self.order = order; self.remindMinutes = remindMinutes
    }

    /// The moment it should ring: its day plus the chosen time. Follows the task if it is moved to another day.
    var fireDate: Date? {
        guard let m = remindMinutes else { return nil }
        return Calendar.current.date(byAdding: .minute, value: m, to: Calendar.current.startOfDay(for: day))
    }
    var timeLabel: String? {
        guard let f = fireDate else { return nil }
        return f.formatted(date: .omitted, time: .shortened)
    }
}

enum HomeTab: String, CaseIterable, Identifiable {
    case good, tasks, bad, saved
    var id: String { rawValue }
    var label: String { switch self { case .good: "Good Habits"; case .bad: "Bad Habits"; case .tasks: "Tasks"; case .saved: "Saved" } }
    var short: String { switch self { case .good: "Good"; case .bad: "Bad"; case .tasks: "Tasks"; case .saved: "Saved" } }
    var symbol: String { switch self { case .tasks: "checklist"; case .good: "heart.fill"; case .bad: "nosign"; case .saved: "bookmark.fill" } }
    /// Outline only until the tab is selected, then filled.
    func symbol(selected: Bool) -> String {
        guard !selected else { return symbol }
        switch self { case .good: return "heart"; case .saved: return "bookmark"; default: return symbol }
    }
}

/// Turns a spoken list ("first call the bank, second buy milk, third...") into separate tasks.
/// Pure text rules, so it works offline and is easy to test. The user always reviews the result.
enum TaskDictation {
    struct Result: Equatable { var day: Date; var titles: [String]; var dayMentioned = false; var minutes: [Int?] = [] }

    private static let weekdays = ["sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4, "thursday": 5, "friday": 6, "saturday": 7]

    static func parse(_ text: String, now: Date = Date(), calendar: Calendar = .current) -> Result {
        var t = " " + text.replacingOccurrences(of: "\n", with: ". ") + " "
        var day = calendar.startOfDay(for: now)
        var mentioned = false

        // which day? ("tomorrow", "on Monday"); default today
        if let r = t.range(of: "\\b(?:for |on )?tomorrow\\b", options: [.regularExpression, .caseInsensitive]) {
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? day; mentioned = true; t.replaceSubrange(r, with: " ")
        } else if let r = t.range(of: "\\b(?:for |on )?(sunday|monday|tuesday|wednesday|thursday|friday|saturday)\\b", options: [.regularExpression, .caseInsensitive]) {
            let name = t[r].lowercased().split(separator: " ").last.map(String.init) ?? ""
            if let w = weekdays[name] {
                var d = day
                for _ in 0..<7 where calendar.component(.weekday, from: d) != w { d = calendar.date(byAdding: .day, value: 1, to: d) ?? d }
                day = d; mentioned = true
            }
            t.replaceSubrange(r, with: " ")
        }
        t = t.replacingOccurrences(of: "\\b(?:for )?today\\b", with: " ", options: [.regularExpression, .caseInsensitive])

        // list markers become separators
        let ordinals = "(?:first(?:ly)?|second(?:ly)?|third(?:ly)?|fourth|fifth|sixth|seventh|eighth|next|then|after that|and then|also|finally|lastly|last but not least|(?:number|task|thing|item)(?: number)?[ ,:#-]*(?:one|two|three|four|five|six|seven|eight|nine|ten|\\d+)|\\d+(?:st|nd|rd|th))"
        t = t.replacingOccurrences(of: "\\b\(ordinals)\\b(?: (?:thing|task|one))?", with: "\u{1}", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: "[.;!?]+", with: "\u{1}", options: .regularExpression)

        let fluff = "^(?:okay|ok|so|well|um|uh|alright|right|yeah|please|let's see|my tasks? (?:are|is)|the tasks? (?:are|is)|tasks?|things? (?:i need to do|to do)|i need to|i have to|i've got to|i want to|i'd like to|i should|i must|i will|i'll|i am going to|i'm going to|is to|is|to|that i need to|and|,|:|-)\\b[\\s,:-]*"
        var titles: [String] = []
        var minutes: [Int?] = []
        for piece in t.components(separatedBy: "\u{1}") {
            var (p0, mins) = extractTime(piece)
            var p = p0.trimmingCharacters(in: CharacterSet(charactersIn: " ,:;-–—\t"))
            var changed = true
            while changed, !p.isEmpty {                                  // peel leading filler words repeatedly
                changed = false
                if let r = p.range(of: fluff, options: [.regularExpression, .caseInsensitive]), r.lowerBound == p.startIndex, !r.isEmpty {
                    p.removeSubrange(r); p = p.trimmingCharacters(in: CharacterSet(charactersIn: " ,:;-–—")); changed = true
                }
            }
            p = p.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
            guard p.count >= 2 else { continue }
            minutes.append(mins)
            titles.append(String(p.prefix(120)).prefix(1).uppercased() + String(p.prefix(120)).dropFirst())
        }
        return Result(day: day, titles: titles, dayMentioned: mentioned, minutes: minutes)
    }

    /// Pulls a spoken time out of a phrase ("meeting at 12:30", "call mom at 3 pm", "at noon").
    /// Returns the phrase without it, and minutes after midnight. Bare "at 3" means 3 pm; "at 9" means 9 am.
    static func extractTime(_ s: String) -> (String, Int?) {
        func cut(_ r: Range<String.Index>) -> String { var x = s; x.replaceSubrange(r, with: " "); return x.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression) }
        if let r = s.range(of: "\\b(?:at |by |@ ?)?noon\\b", options: [.regularExpression, .caseInsensitive]) { return (cut(r), 12 * 60) }
        if let r = s.range(of: "\\b(?:at |by |@ ?)?midnight\\b", options: [.regularExpression, .caseInsensitive]) { return (cut(r), 0) }
        // 12:30, 3 pm, 3:15 p.m., with optional "at"
        let pat = "\\b(?:(?:at|by|@) ?)?(\\d{1,2})(?:(?::|\\.)(\\d{2}))?\\s*(a\\.?m\\.?|p\\.?m\\.?)?(?![\\d:])"
        guard let re = try? NSRegularExpression(pattern: pat, options: [.caseInsensitive]) else { return (s, nil) }
        for m in re.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
            guard let full = Range(m.range, in: s), let hr = Range(m.range(at: 1), in: s), var h = Int(s[hr]) else { continue }
            let hasAt = s[full].lowercased().hasPrefix("at") || s[full].lowercased().hasPrefix("by") || s[full].hasPrefix("@")
            let mins = Range(m.range(at: 2), in: s).flatMap { Int(s[$0]) }
            let ap = Range(m.range(at: 3), in: s).map { s[$0].lowercased().replacingOccurrences(of: ".", with: "") }
            // a bare number is only a time when it has "at", a colon or am/pm ("buy 3 apples" is not)
            guard hasAt || mins != nil || ap != nil, h <= 24, (mins ?? 0) < 60 else { continue }
            if let ap { if ap == "pm", h < 12 { h += 12 } else if ap == "am", h == 12 { h = 0 } }
            else if h >= 1 && h <= 6 { h += 12 }                      // "at 3" → afternoon
            guard h < 24 || (h == 24 && (mins ?? 0) == 0) else { continue }
            return (cut(full), (h % 24) * 60 + (mins ?? 0))
        }
        return (s, nil)
    }
}

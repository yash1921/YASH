import Foundation
import SwiftData

/// "Start from scratch" for the whole app, with an undo. Before anything is erased, everything is written to one
/// backup file; Undo reads it back. There is only ever one backup (the most recent reset).
@MainActor enum DataReset {
    private struct Snap: Codable {
        struct H: Codable { var id: UUID; var createdAt: Date; var name, emoji, kindRaw, slotRaw: String; var colorIndex: Int; var planRaw: String; var sortOrder: Int?; var logs: [Date]; var steps: [S] }
        struct S: Codable { var day: Date; var title: String }
        struct T: Codable { var id: UUID; var createdAt: Date; var title: String; var day: Date; var done: Bool; var doneAt: Date?; var order: Int; var remindMinutes: Int? }
        struct V: Codable { var id: UUID; var createdAt: Date; var urlString, title, categoryRaw: String; var done: Bool }
        struct R: Codable { var id: UUID; var title, tag, icon: String; var createdAt, startDate: Date; var endDate: Date?; var accent: Int; var steps: [RS] }
        struct RS: Codable { var id: UUID; var title: String; var order: Int; var done: Bool; var doneAt: Date?; var resources: [StepResource] }
        var habits: [H] = [], tasks: [T] = [], saved: [V] = [], roadmaps: [R] = []
        var ritual = "", ticks = ""
        var care: [String: String]? = nil          // eye / scalp session days, for streaks
    }

    private static var file: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("yash-reset-backup.json")
    }
    static var hasBackup: Bool { FileManager.default.fileExists(atPath: file.path) }

    /// Saves a backup, then erases every habit, task, saved link and roadmap, and clears the morning ritual.
    static func resetAll(_ context: ModelContext) throws {
        var s = Snap()
        let habits = try context.fetch(FetchDescriptor<Habit>())
        s.habits = habits.map { h in
            Snap.H(id: h.id, createdAt: h.createdAt, name: h.name, emoji: h.emoji, kindRaw: h.kindRaw, slotRaw: h.slotRaw, colorIndex: h.colorIndex, planRaw: h.planRaw, sortOrder: h.sortOrder,
                   logs: (h.logs ?? []).map(\.day), steps: (h.stepLogs ?? []).map { Snap.S(day: $0.day, title: $0.title) })
        }
        let tasks = try context.fetch(FetchDescriptor<DayTask>())
        s.tasks = tasks.map { Snap.T(id: $0.id, createdAt: $0.createdAt, title: $0.title, day: $0.day, done: $0.done, doneAt: $0.doneAt, order: $0.order, remindMinutes: $0.remindMinutes) }
        let saved = try context.fetch(FetchDescriptor<SavedItem>())
        s.saved = saved.map { Snap.V(id: $0.id, createdAt: $0.createdAt, urlString: $0.urlString, title: $0.title, categoryRaw: $0.categoryRaw, done: $0.done) }
        let roadmaps = try context.fetch(FetchDescriptor<Roadmap>())
        s.roadmaps = roadmaps.map { r in
            Snap.R(id: r.id, title: r.title, tag: r.tag, icon: r.icon, createdAt: r.createdAt, startDate: r.startDate, endDate: r.endDate, accent: r.accent,
                   steps: r.steps.map { Snap.RS(id: $0.id, title: $0.title, order: $0.order, done: $0.done, doneAt: $0.doneAt, resources: $0.resources) })
        }
        let d = UserDefaults.standard
        s.ritual = d.string(forKey: "yash.ritual") ?? RitualView.defaults.joined(separator: "\n")
        s.ticks = d.string(forKey: "yash.ritual.ticks") ?? ""
        s.care = Dictionary(uniqueKeysWithValues: CareLog.allKeys.map { ($0, d.string(forKey: $0) ?? "") })
        try JSONEncoder().encode(s).write(to: file, options: .atomic)      // backup first: if this fails, nothing is erased

        habits.forEach(context.delete); tasks.forEach(context.delete); saved.forEach(context.delete); roadmaps.forEach(context.delete)
        try context.save()
        d.set("", forKey: "yash.ritual"); d.set("", forKey: "yash.ritual.ticks")
        CareLog.allKeys.forEach { d.set("", forKey: $0) }
        Reminders.refresh(context)
    }

    /// Puts everything from the last reset back.
    static func undo(_ context: ModelContext) throws {
        let s = try JSONDecoder().decode(Snap.self, from: Data(contentsOf: file))
        for h in s.habits {
            let m = Habit(name: h.name, emoji: h.emoji, kind: HabitKind(rawValue: h.kindRaw) ?? .good, slot: TimeSlot(rawValue: h.slotRaw) ?? .morning, colorIndex: h.colorIndex, plan: [:])
            m.id = h.id; m.createdAt = h.createdAt; m.planRaw = h.planRaw; m.sortOrder = h.sortOrder ?? 0
            context.insert(m)
            for day in h.logs { let l = HabitLog(day: day); l.habit = m; context.insert(l) }
            for st in h.steps { let l = StepLog(day: st.day, title: st.title); l.habit = m; context.insert(l) }
        }
        for t in s.tasks {
            let m = DayTask(title: t.title, day: t.day, order: t.order, remindMinutes: t.remindMinutes)
            m.id = t.id; m.createdAt = t.createdAt; m.done = t.done; m.doneAt = t.doneAt
            context.insert(m)
        }
        for v in s.saved {
            let m = SavedItem(urlString: v.urlString, title: v.title, category: SavedCategory(rawValue: v.categoryRaw) ?? .other)
            m.id = v.id; m.createdAt = v.createdAt; m.done = v.done
            context.insert(m)
        }
        for r in s.roadmaps {
            let m = Roadmap(title: r.title, tag: r.tag, icon: r.icon, startDate: r.startDate, endDate: r.endDate, accent: r.accent)
            m.id = r.id; m.createdAt = r.createdAt; m.tag = r.tag; m.icon = r.icon
            context.insert(m)
            for st in r.steps {
                let x = RoadmapStep(title: st.title, order: st.order)
                x.id = st.id; x.done = st.done; x.doneAt = st.doneAt; x.resources = st.resources; x.roadmap = m
                context.insert(x)
            }
        }
        try context.save()
        let d = UserDefaults.standard
        d.set(s.ritual, forKey: "yash.ritual"); d.set(s.ticks, forKey: "yash.ritual.ticks")
        for (k, v) in s.care ?? [:] { d.set(v, forKey: k) }
        try? FileManager.default.removeItem(at: file)
        Reminders.refresh(context)
    }
}

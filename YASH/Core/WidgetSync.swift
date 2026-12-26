import Foundation
import WidgetKit

/// Writes today's snapshot for the home-screen widget. The SwiftData store itself is never moved or shared.
enum WidgetSync {
    /// `opened` is true when the app is in the foreground; that is what stops the widget's "open YASH" nudge.
    static func refresh(habits: [Habit], tasks: [DayTask], opened: Bool, today: Date = Date()) {
        let previous = WidgetSnapshot.load()
        let day = HabitLogic.startOfDay(today)
        let good = habits.filter { $0.kind == .good }
        let planned = good.filter { HabitLogic.isPlanned($0.plan, on: day) }
        let snap = WidgetSnapshot(
            updated: today,
            lastOpened: opened ? today : previous?.lastOpened,
            streak: HabitLogic.overallStreak(doneSets: good.map { $0.doneDays }, today: today),
            habits: planned.map { .init(id: $0.id.uuidString, title: $0.name, done: $0.isDone(day), slot: $0.slotRaw) },
            tasks: tasks.filter { HabitLogic.startOfDay($0.day) == day }.sorted { $0.order < $1.order }
                .map { .init(id: $0.id.uuidString, title: $0.title, done: $0.done, minutes: $0.remindMinutes) })
        guard snap != previous.map({ var s = $0; s.updated = today; s.lastOpened = opened ? today : s.lastOpened; return s }) else { return }
        snap.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

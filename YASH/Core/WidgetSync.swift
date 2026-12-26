import Foundation
import WidgetKit

/// Writes today's snapshot for the home-screen widget. The SwiftData store itself is never moved or shared.
enum WidgetSync {
    static func refresh(habits: [Habit], tasks: [DayTask], today: Date = Date()) {
        let day = HabitLogic.startOfDay(today)
        let good = habits.filter { $0.kind == .good }
        let planned = good.filter { HabitLogic.isPlanned($0.plan, on: day) }
        let snap = WidgetSnapshot(
            updated: today,
            streak: HabitLogic.overallStreak(doneSets: good.map { $0.doneDays }, today: today),
            habits: planned.map { .init(id: $0.id.uuidString, title: $0.name, done: $0.isDone(day)) },
            tasks: tasks.filter { HabitLogic.startOfDay($0.day) == day }.sorted { $0.order < $1.order }
                .map { .init(id: $0.id.uuidString, title: $0.title, done: $0.done) })
        guard snap != WidgetSnapshot.load().map({ var s = $0; s.updated = today; return s }) else { return }
        snap.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

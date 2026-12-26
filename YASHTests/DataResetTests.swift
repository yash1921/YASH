import XCTest
import SwiftData
@testable import YASH

@MainActor
final class DataResetTests: XCTestCase {
    func testResetErasesEverythingAndUndoBringsItBack() throws {
        let container = try ModelContainer(for: Habit.self, HabitLog.self, DayTask.self, StepLog.self, SavedItem.self, Roadmap.self, RoadmapStep.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let ctx = container.mainContext
        let h = Habit(name: "Hair care", emoji: "✨", kind: .good, slot: .morning, colorIndex: 1, plan: [2: ["Wash"]])
        ctx.insert(h)
        let l = HabitLog(day: HabitLogic.startOfDay(Date())); l.habit = h; ctx.insert(l)
        ctx.insert(DayTask(title: "Buy milk", day: Date()))
        ctx.insert(SavedItem(urlString: "https://example.com", title: "Link", category: .other))
        let r = Roadmap(title: "Painting"); ctx.insert(r)
        let st = RoadmapStep(title: "Strokes", order: 0); st.done = true; st.roadmap = r; ctx.insert(st)
        try ctx.save()
        UserDefaults.standard.set("Water\nBed", forKey: "yash.ritual")

        try DataReset.resetAll(ctx)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Habit>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<HabitLog>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<DayTask>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<SavedItem>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Roadmap>()), 0)
        XCTAssertEqual(UserDefaults.standard.string(forKey: "yash.ritual"), "")
        XCTAssertTrue(DataReset.hasBackup)

        try DataReset.undo(ctx)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Habit>()), 1)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<HabitLog>()), 1)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<DayTask>()), 1)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<SavedItem>()), 1)
        let rs = try ctx.fetch(FetchDescriptor<Roadmap>())
        XCTAssertEqual(rs.count, 1); XCTAssertEqual(rs.first?.steps.count, 1); XCTAssertTrue(rs.first?.steps.first?.done == true)
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<Habit>()).first?.plan[2], ["Wash"])
        XCTAssertEqual(UserDefaults.standard.string(forKey: "yash.ritual"), "Water\nBed")
        XCTAssertFalse(DataReset.hasBackup)
    }
}

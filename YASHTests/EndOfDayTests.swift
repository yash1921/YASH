import XCTest
@testable import YASH

final class EndOfDayTests: XCTestCase {
    func testForgottenListsOnlyOpenHabitsDueToday() {
        let names = Reminders.forgotten([("Green tea", true, false), ("Stretch", true, true), ("Gym", false, false), ("Read", true, false)])
        XCTAssertEqual(names, ["Green tea", "Read"])
    }

    func testTextNamesTheHabits() {
        XCTAssertEqual(Reminders.forgottenText(["Green tea"]), "Yash, you forgot to tick Green tea. Did you do it?")
        XCTAssertTrue(Reminders.forgottenText(["A", "B"]).contains("A and B"))
        XCTAssertTrue(Reminders.forgottenText(["A", "B", "C", "D", "E"]).contains("2 more"))
    }

    func testTonightIsSpecificAndLaterNightsAreGeneral() {
        let cal = Calendar.current
        let noon = cal.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
        let plan = Reminders.endOfDayPlan(forgotten: ["Green tea"], hasHabits: true, now: noon, days: 3)
        XCTAssertEqual(plan.count, 3)
        XCTAssertTrue(plan[0].body.contains("Green tea"))
        XCTAssertFalse(plan[1].body.contains("Green tea"))
        // all ticked tonight: no alert tonight, later nights still check
        XCTAssertEqual(Reminders.endOfDayPlan(forgotten: [], hasHabits: true, now: noon, days: 3).count, 2)
        // no habits at all: nothing
        XCTAssertTrue(Reminders.endOfDayPlan(forgotten: [], hasHabits: false, now: noon).isEmpty)
        // after 9:30 pm tonight is skipped
        let late = cal.date(bySettingHour: 22, minute: 0, second: 0, of: Date())!
        XCTAssertEqual(Reminders.endOfDayPlan(forgotten: ["x"], hasHabits: true, now: late, days: 3).count, 2)
    }
}

import XCTest
@testable import YASH

final class CareLogTests: XCTestCase {
    func testStreakCountsDaysInARowAndTodayCanBeOpen() {
        let d = UserDefaults(suiteName: "carelog.test")!; d.removePersistentDomain(forName: "carelog.test")
        let cal = Calendar.current, today = cal.startOfDay(for: Date())
        for back in [1, 2, 3, 5] { CareLog.record(.eyes, on: cal.date(byAdding: .day, value: -back, to: today)!, defaults: d) }
        XCTAssertEqual(CareLog.streak(.eyes, now: today, defaults: d), 3)     // today not done yet: still 3
        CareLog.record(.eyes, on: today, defaults: d)
        XCTAssertEqual(CareLog.streak(.eyes, now: today, defaults: d), 4)
        XCTAssertEqual(CareLog.streak(.scalp, now: today, defaults: d), 0)
    }
}

final class WaterLogTests: XCTestCase {
    func testCountsGoalAndStreak() {
        let d = UserDefaults(suiteName: "waterlog.test")!; d.removePersistentDomain(forName: "waterlog.test")
        XCTAssertEqual(WaterLog.goal(defaults: d), 8)
        WaterLog.setGoal(3, defaults: d)
        let cal = Calendar.current, today = cal.startOfDay(for: Date())
        WaterLog.set(3, on: cal.date(byAdding: .day, value: -2, to: today)!, defaults: d)
        WaterLog.set(4, on: cal.date(byAdding: .day, value: -1, to: today)!, defaults: d)
        WaterLog.set(2, on: today, defaults: d)
        XCTAssertEqual(WaterLog.count(on: today, defaults: d), 2)
        XCTAssertEqual(WaterLog.streak(now: today, defaults: d), 2)        // today still open
        WaterLog.set(3, on: today, defaults: d)
        XCTAssertEqual(WaterLog.streak(now: today, defaults: d), 3)
        WaterLog.set(0, on: today, defaults: d)
        XCTAssertEqual(WaterLog.count(on: today, defaults: d), 0)
    }
}

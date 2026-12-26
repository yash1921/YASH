import XCTest
import SwiftData
@testable import YASH

final class LogicTests: XCTestCase {
    private var cal = Calendar(identifier: .gregorian)
    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.startOfDay(for: cal.date(from: DateComponents(year: y, month: m, day: d))!) }

    func testMonthHasOneSquarePerDay() {
        XCTAssertEqual(HabitLogic.monthDays(containing: day(2026, 12, 25), calendar: cal).count, 31)
        XCTAssertEqual(HabitLogic.monthDays(containing: day(2026, 11, 3), calendar: cal).count, 30)
        XCTAssertEqual(HabitLogic.monthDays(containing: day(2028, 2, 10), calendar: cal).count, 29)
        XCTAssertEqual(HabitLogic.monthDays(containing: day(2027, 2, 10), calendar: cal).count, 28)
    }

    func testNoPlanMeansEveryDay() {
        XCTAssertTrue(HabitLogic.isPlanned([:], on: day(2026, 12, 25), calendar: cal))
    }

    func testPlanOnlyCountsDaysWithSteps() {
        let plan = [2: ["Wash hair"], 3: ["Scalp massage"]]       // Mon, Tue
        XCTAssertTrue(HabitLogic.isPlanned(plan, on: day(2026, 12, 21), calendar: cal))    // Monday
        XCTAssertFalse(HabitLogic.isPlanned(plan, on: day(2026, 12, 23), calendar: cal))   // Wednesday
        XCTAssertEqual(HabitLogic.steps(plan, on: day(2026, 12, 22), calendar: cal), ["Scalp massage"])
    }

    func testStreakSkipsRestDaysAndOpenToday() {
        let plan = [2: ["a"], 3: ["b"]]                                   // Mon + Tue only
        let done: Set<Date> = [day(2026, 12, 14), day(2026, 12, 15), day(2026, 12, 21)]
        // Today = Tue 22 Dec, not yet done: Mon 21 done, rest days skipped, Tue 15 and Mon 14 done -> 3
        XCTAssertEqual(HabitLogic.streak(done: done, plan: plan, today: day(2026, 12, 22), calendar: cal), 3)
        // A missed planned day breaks it
        XCTAssertEqual(HabitLogic.streak(done: [day(2026, 12, 21)], plan: plan, today: day(2026, 12, 22), calendar: cal), 1)
        XCTAssertEqual(HabitLogic.streak(done: [day(2026, 12, 14)], plan: plan, today: day(2026, 12, 22), calendar: cal), 0)
    }

    func testTimeSlots() {
        func at(_ h: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: h))! }
        XCTAssertEqual(TimeSlot.current(at(7), calendar: cal), .morning)
        XCTAssertEqual(TimeSlot.current(at(13), calendar: cal), .afternoon)
        XCTAssertEqual(TimeSlot.current(at(19), calendar: cal), .evening)
        XCTAssertEqual(TimeSlot.current(at(23), calendar: cal), .night)
        XCTAssertEqual(TimeSlot.current(at(2), calendar: cal), .night)
    }

    func testRotationNeverRepeatsLast() {
        let key = "test.rotation"; UserDefaults.standard.removeObject(forKey: key)
        var last = Rotation.pick(Array(0..<5), key: key)
        for _ in 0..<200 { let n = Rotation.pick(Array(0..<5), key: key); XCTAssertNotEqual(n, last); last = n }
    }

    @MainActor func testWeeklyPlanRoundTripAndToggle() throws {
        let c = try ModelContainer(for: Habit.self, HabitLog.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let ctx = c.mainContext
        let h = Habit(name: "Hair care routine", emoji: "💇", kind: .good, slot: .night, colorIndex: 1,
                      plan: [2: ["Wash hair"], 3: ["Scalp oil", "Massage 5 min"]])
        ctx.insert(h)
        XCTAssertEqual(h.plan[3], ["Scalp oil", "Massage 5 min"])
        let d = day(2026, 12, 21)
        h.toggle(d, in: ctx); XCTAssertTrue(h.isDone(d))
        h.toggle(d, in: ctx); XCTAssertFalse(h.isDone(d))
    }
}

final class ReminderAndFeedbackTests: XCTestCase {
    private let cal = Calendar(identifier: .gregorian)
    private func at(_ d: Int, _ h: Int, _ m: Int = 0) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h, minute: m))! }

    func testOnlyFourSlotsExist() { XCTAssertEqual(TimeSlot.allCases.map(\.rawValue), ["morning", "afternoon", "evening", "night"]) }

    func testOldAllDayHabitsFallBackToMorning() {
        let h = Habit(name: "x", emoji: "x", kind: .good, slot: .night, colorIndex: 0, plan: [:]); h.slotRaw = "allDay"
        XCTAssertEqual(h.slot, .morning)
    }

    func testSlotOrderStartsAtNow() {
        XCTAssertEqual(TimeSlot.ordered(from: .evening), [.evening, .night, .morning, .afternoon])
    }

    func testRemindersOnlyForSlotsWithHabitsAndSkipDoneSlotToday() {
        let habits = [Reminders.Input(kind: .good, slot: .morning, doneToday: true, plannedToday: true),
                      Reminders.Input(kind: .good, slot: .evening, doneToday: false, plannedToday: true)]
        let items = Reminders.plan(habits, now: at(25, 9), days: 2, calendar: cal)
        // Today: morning is done -> skipped; evening pending -> kept. Tomorrow: morning + evening.
        XCTAssertEqual(items.map(\.slot), [.evening, .morning, .evening])
        XCTAssertFalse(items.contains { $0.slot == .afternoon || $0.slot == .night })
    }

    func testBadHabitsRemindAtNightAndPastTimesAreDropped() {
        let items = Reminders.plan([Reminders.Input(kind: .bad, slot: .morning, doneToday: false, plannedToday: true)], now: at(25, 23), days: 2, calendar: cal)
        XCTAssertEqual(items.count, 1)                         // tonight's 22:15 already passed
        XCTAssertEqual(items.first?.slot, .night)
    }

    func testYesterdayMessage() {
        let y = cal.startOfDay(for: at(24, 12)), today = at(25, 9)
        let created = at(1, 8)
        let all = Yesterday.result([([:], [y], created), ([:], [y], created)], today: today, calendar: cal)
        XCTAssertEqual(all, .init(done: 2, total: 2))
        XCTAssertTrue(Yesterday.message(all, dayOfYear: 3)!.text.contains("Yash"))
        let some = Yesterday.result([([:], [y], created), ([:], [], created)], today: today, calendar: cal)
        XCTAssertEqual(some, .init(done: 1, total: 2))
        // a habit created today wasn't due yesterday
        XCTAssertEqual(Yesterday.result([([:], [], at(25, 8))], today: today, calendar: cal).total, 0)
        XCTAssertNil(Yesterday.message(.init(done: 0, total: 0), dayOfYear: 1))
    }
}

final class DictationTests: XCTestCase {
    private let cal = Calendar(identifier: .gregorian)
    private var now: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 8))! }   // a Monday

    func testOrdinalList() {
        let r = TaskDictation.parse("Okay, first I need to call the bank, second buy milk, third send the invoice, fourth pack my gym bag", now: now, calendar: cal)
        XCTAssertEqual(r.titles, ["Call the bank", "Buy milk", "Send the invoice", "Pack my gym bag"])
        XCTAssertEqual(r.day, cal.startOfDay(for: now))
    }

    func testThenAndSentences() {
        let r = TaskDictation.parse("Write the report. Then email Sam, and then book the flight.", now: now, calendar: cal)
        XCTAssertEqual(r.titles, ["Write the report", "Email Sam", "Book the flight"])
    }

    func testTomorrowAndWeekday() {
        let t = TaskDictation.parse("For tomorrow first buy tickets second pay rent", now: now, calendar: cal)
        XCTAssertEqual(t.titles, ["Buy tickets", "Pay rent"])
        XCTAssertEqual(t.day, cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: now)!))
        let w = TaskDictation.parse("on Friday first plan the trip", now: now, calendar: cal)
        XCTAssertEqual(cal.component(.weekday, from: w.day), 6)
        XCTAssertEqual(w.titles, ["Plan the trip"])
    }

    func testSingleTaskAndEmpty() {
        XCTAssertEqual(TaskDictation.parse("renew my passport", now: now, calendar: cal).titles, ["Renew my passport"])
        XCTAssertTrue(TaskDictation.parse("   ", now: now, calendar: cal).titles.isEmpty)
    }

    func testMorningNudgeOnlyForDaysWithPendingTasks() {
        let today = cal.startOfDay(for: now), tomorrow = cal.date(byAdding: .day, value: 1, to: today)!
        let early = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 6))!
        let n = Reminders.taskPlan(pendingPerDay: [today: 4, tomorrow: 0], now: early, days: 3, calendar: cal)
        XCTAssertEqual(n.count, 1); XCTAssertEqual(n.first?.count, 4); XCTAssertEqual(n.first?.weekday, "Monday")
        // 8:00 has passed -> no nudge for today
        XCTAssertTrue(Reminders.taskPlan(pendingPerDay: [today: 4], now: now.addingTimeInterval(3600), days: 1, calendar: cal).isEmpty)
    }
}

final class SpokenListTests: XCTestCase {
    private let cal = Calendar(identifier: .gregorian)
    private let now = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 8))!

    func testTaskOneTwoThreeSpoken() {
        let r = TaskDictation.parse("Okay, task one is that I'll be reading a book. Task two is I'll be doing my taxes. Task three is going for a run.", now: now, calendar: cal)
        XCTAssertEqual(r.titles.count, 3, "\(r.titles)")
        XCTAssertEqual(r.titles.first, "That I'll be reading a book")
    }

    func testNoPunctuationAndDigits() {
        let a = TaskDictation.parse("task one reading a book task two doing the laundry task three call mom", now: now, calendar: cal)
        XCTAssertEqual(a.titles, ["Reading a book", "Doing the laundry", "Call mom"])
        let b = TaskDictation.parse("Task 1 read a book Task 2 do the laundry Task 3 call mom", now: now, calendar: cal)
        XCTAssertEqual(b.titles, ["Read a book", "Do the laundry", "Call mom"])
        let c = TaskDictation.parse("task number one read a book, task number two do the laundry", now: now, calendar: cal)
        XCTAssertEqual(c.titles, ["Read a book", "Do the laundry"])
    }

    func testDayOnlyOverridesWhenSpoken() {
        XCTAssertFalse(TaskDictation.parse("first read a book", now: now, calendar: cal).dayMentioned)
        XCTAssertTrue(TaskDictation.parse("tomorrow first read a book", now: now, calendar: cal).dayMentioned)
    }
}

final class StepTrackingTests: XCTestCase {
    @MainActor func testTickingEveryDetailCompletesTheDay() throws {
        let c = try ModelContainer(for: Habit.self, HabitLog.self, StepLog.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let ctx = c.mainContext
        let today = HabitLogic.startOfDay(Date())
        let wd = Calendar.current.component(.weekday, from: today)
        let h = Habit(name: "Hair care", emoji: "💇", kind: .good, slot: .night, colorIndex: 0, plan: [wd: ["Scalp oil", "Massage"]])
        ctx.insert(h)
        h.toggleStep("Scalp oil", on: today, in: ctx)
        XCTAssertFalse(h.isDone(today), "one of two details is not a finished day")
        h.toggleStep("Massage", on: today, in: ctx)
        XCTAssertTrue(h.isDone(today))
        h.toggleStep("Massage", on: today, in: ctx)
        XCTAssertFalse(h.isDone(today), "un-ticking a detail reopens the day")
        // the big check ticks everything, and undoing clears it
        h.toggle(today, in: ctx)
        XCTAssertEqual(h.doneSteps(on: today), ["Scalp oil", "Massage"])
        h.toggle(today, in: ctx)
        XCTAssertTrue(h.doneSteps(on: today).isEmpty)
    }
}

final class SavedLinkTests: XCTestCase {
    func testSourcesAndDefaults() {
        XCTAssertEqual(SavedLink.source(of: "https://www.instagram.com/reel/abc/"), .instagram)
        XCTAssertEqual(SavedLink.source(of: "youtu.be/xyz"), .youtube)
        XCTAssertEqual(SavedLink.source(of: "https://example.com/a"), .web)
        XCTAssertEqual(SavedLink.defaultCategory(for: "https://www.youtube.com/watch?v=1"), .watch)
        XCTAssertEqual(SavedLink.defaultTitle(for: "https://www.youtube.com/playlist?list=PL1"), "YouTube playlist")
        XCTAssertEqual(SavedLink.defaultTitle(for: "https://www.instagram.com/reel/abc/"), "Instagram reel")
    }
    func testRejectsNonLinks() {
        XCTAssertNil(SavedLink.url(from: "buy milk"))
        XCTAssertNil(SavedLink.url(from: ""))
        XCTAssertNotNil(SavedLink.url(from: "instagram.com/p/xyz"))
    }
}

final class TimedTaskTests: XCTestCase {
    private let cal = Calendar(identifier: .gregorian)
    private let now = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 8))!

    func testTimeExtraction() {
        XCTAssertEqual(TaskDictation.extractTime("Meeting at 12:30").1, 12 * 60 + 30)
        XCTAssertEqual(TaskDictation.extractTime("Call mom at 3 pm").1, 15 * 60)
        XCTAssertEqual(TaskDictation.extractTime("Gym at 6:15 a.m.").1, 6 * 60 + 15)
        XCTAssertEqual(TaskDictation.extractTime("Lunch at noon").1, 12 * 60)
        XCTAssertEqual(TaskDictation.extractTime("Standup at 9").1, 9 * 60)
        XCTAssertNil(TaskDictation.extractTime("Buy 3 apples").1)
        XCTAssertEqual(TaskDictation.extractTime("Meeting at 12:30").0.trimmingCharacters(in: .whitespaces), "Meeting")
    }

    func testSpokenListKeepsTimesPerTask() {
        let r = TaskDictation.parse("Task one, meeting at 12:30. Task two, buy milk. Task three, call the bank at 4 pm.", now: now, calendar: cal)
        XCTAssertEqual(r.titles, ["Meeting", "Buy milk", "Call the bank"])
        XCTAssertEqual(r.minutes, [12 * 60 + 30, nil, 16 * 60])
    }

    func testAlertsOnlyFutureUnfinished() {
        let f = { (h: Int) in self.cal.date(bySettingHour: h, minute: 0, second: 0, of: self.now)! }
        let a = Reminders.taskAlerts([(UUID(), "Past", f(7), false), (UUID(), "Done", f(12), true), (UUID(), "Later", f(15), false), (UUID(), "Soon", f(10), false), (UUID(), "No time", nil, false)], now: now)
        XCTAssertEqual(a.map(\.title), ["Soon", "Later"])
    }
}


final class RoadmapTests: XCTestCase {
    func testLinksAreSplitFromTitleAndIconsSuggested() {
        let r = StepResource.extract(from: "Watch shapes intro https://www.youtube.com/watch?v=abc")
        XCTAssertEqual(r.title, "Watch shapes intro")
        XCTAssertEqual(r.links.count, 1)
        XCTAssertEqual(r.links.first?.symbol, "play.rectangle.fill")
        XCTAssertEqual(RoadmapIcons.suggest(for: "Painting"), "paintbrush.pointed.fill")
        XCTAssertEqual(RoadmapIcons.suggest(for: "Zebra"), "graduationcap.fill")
    }

    private var cal = Calendar(identifier: .gregorian)
    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.startOfDay(for: cal.date(from: DateComponents(year: y, month: m, day: d))!) }

    func testParsesNumberedBulletedAndSkipsHeadings() {
        let text = """
        # Learn painting
        Week 1:
        1. Learn basic brush strokes
        2) Practise colour mixing
        - **Sketch** simple shapes
        Phase 2
        • Paint a landscape
        """
        XCTAssertEqual(RoadmapPlanner.parse(text), ["Learn basic brush strokes", "Practise colour mixing", "Sketch simple shapes", "Paint a landscape"])
    }

    func testWeekHeadingsWithTextAreSkippedWhenBulletsFollow() {
        let text = "Week 1: Basics\n- Hold the brush\n- Mix two colours\nWeek 2: Practice\n- Paint a still life"
        XCTAssertEqual(RoadmapPlanner.parse(text), ["Hold the brush", "Mix two colours", "Paint a still life"])
        XCTAssertEqual(RoadmapPlanner.title(from: "# Learn painting\n1. Brushes"), "Learn painting")
    }

    func testIconNames() {
        XCTAssertEqual(HabitIconSet.title(for: "figure.mind.and.body"), "Meditation")
        XCTAssertNotNil(HabitIconSet.title(for: HabitIconSet.symbols[0]))
    }

    func testPastedRoadmapKeepsResourcesWithTheirSteps() {
        let paste = """
        # Watercolour in 3 steps
        1. **Learn basic brush strokes**
           - Resource: https://www.youtube.com/watch?v=abc
        2. Practise colour mixing
           - [Colour guide](https://example.com/colours)
           - https://example.com/second
        3. Paint a simple landscape https://example.com/land
        """
        let s = RoadmapPlanner.parseDetailed(paste)
        XCTAssertEqual(s.map(\.title), ["Learn basic brush strokes", "Practise colour mixing", "Paint a simple landscape"])
        XCTAssertEqual(s[0].links.count, 1)
        XCTAssertEqual(s[1].links.map(\.title).first, "Colour guide")
        XCTAssertEqual(s[1].links.count, 2)
        XCTAssertEqual(s[2].links.first?.value, "https://example.com/land")
    }
}

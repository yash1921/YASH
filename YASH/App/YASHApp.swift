import SwiftUI
import SwiftData

@main
struct YASHApp: App {
    @AppStorage("yash.palette") private var palette = 0          // changing it rebuilds the screens in the new colour
    @State private var showSplash = !ProcessInfo.processInfo.arguments.contains("-no-splash")
    @State private var showEyes = ProcessInfo.processInfo.arguments.contains("-debug-eyes")
    @State private var showRitual = ProcessInfo.processInfo.arguments.contains("-debug-ritual")

    #if DEBUG
    static func debugInt(_ flag: String) -> Int? {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: flag), i + 1 < a.count { return Int(a[i + 1]) }
        return nil
    }
    static func seedCare() {
        let cal = Calendar.current
        WaterLog.set(5)
        for back in [1, 2, 3] { WaterLog.set(8, on: cal.date(byAdding: .day, value: -back, to: Date())!) }
        for back in [0, 1, 2, 4] { CareLog.record(.scalp, on: cal.date(byAdding: .day, value: -back, to: Date())!) }
        for back in [1, 2, 3, 4, 5] { CareLog.record(.eyes, on: cal.date(byAdding: .day, value: -back, to: Date())!) }
    }
    #endif

    /// The morning ritual shows once a day (the first launch), not on every launch.
    static func ritualDue() -> Bool {
        let today = Date().formatted(.iso8601.year().month().day())
        if UserDefaults.standard.string(forKey: "yash.ritual.shownDay") == today { return false }
        UserDefaults.standard.set(today, forKey: "yash.ritual.shownDay")
        return true
    }

    private static var debugEyeStep: Int {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-debug-eyes-step"), i + 1 < a.count, let n = Int(a[i + 1]) { return n }
        #endif
        return -1
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                HomeView().id(palette)
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-debug-scalp") {
                    ScalpMassageView(onDone: {}, startStep: Self.debugInt("-debug-scalp-step") ?? -1).zIndex(3)
                }
                if ProcessInfo.processInfo.arguments.contains("-debug-guasha") {
                    GuaShaView(onDone: {}, startStep: Self.debugInt("-debug-guasha-step") ?? -1).zIndex(3)
                }
                if ProcessInfo.processInfo.arguments.contains("-debug-reward") { RewardView(kind: .scalp, onDone: {}).zIndex(3).onAppear { Self.seedCare() } }
                if ProcessInfo.processInfo.arguments.contains("-debug-widget") { WidgetPreviewDebug().zIndex(3) }
                #endif
                if showSplash {
                    SplashView { withAnimation(.easeInOut(duration: 0.45)) { showSplash = false; showEyes = true } }
                        .transition(.opacity).zIndex(1)
                }
                if showEyes {
                    EyeExerciseView(onDone: { withAnimation(.easeInOut(duration: 0.45)) { showEyes = false; showRitual = Self.ritualDue() } }, startStep: Self.debugEyeStep)
                        .transition(.opacity).zIndex(2)
                }
                if showRitual {
                    RitualView { withAnimation(.easeInOut(duration: 0.45)) { showRitual = false } }
                        .transition(.opacity).zIndex(2)
                }
            }
            .preferredColorScheme(.dark)
            .onAppear { Palettes.settleIcon() }
            .onReceive(NotificationCenter.default.publisher(for: .yashOpenEyes)) { _ in withAnimation(.easeInOut(duration: 0.4)) { showEyes = true } }
        }
        .modelContainer(for: [Habit.self, HabitLog.self, DayTask.self, StepLog.self, SavedItem.self, Roadmap.self, RoadmapStep.self])
    }
}

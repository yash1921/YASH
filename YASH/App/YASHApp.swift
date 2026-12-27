import SwiftUI
import SwiftData

@main
struct YASHApp: App {
    @AppStorage("yash.palette") private var palette = 0          // changing it rebuilds the screens in the new colour
    @State private var showSplash = !ProcessInfo.processInfo.arguments.contains("-no-splash")
    @State private var showEyes = ProcessInfo.processInfo.arguments.contains("-debug-eyes")
    @State private var showRitual = ProcessInfo.processInfo.arguments.contains("-debug-ritual")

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
                if ProcessInfo.processInfo.arguments.contains("-debug-widget") { WidgetPreviewDebug().zIndex(3) }
                #endif
                if showSplash {
                    SplashView { withAnimation(.easeInOut(duration: 0.45)) { showSplash = false; if EyeWindow.pending() { showEyes = true } else { showRitual = true } } }
                        .transition(.opacity).zIndex(1)
                }
                if showEyes {
                    EyeExerciseView(onDone: { withAnimation(.easeInOut(duration: 0.45)) { showEyes = false; showRitual = true } }, startStep: Self.debugEyeStep)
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

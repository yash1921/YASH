import SwiftUI
import SwiftData

@main
struct YASHApp: App {
    @AppStorage("yash.palette") private var palette = 0          // changing it rebuilds the screens in the new colour
    @State private var showSplash = !ProcessInfo.processInfo.arguments.contains("-no-splash")
    @State private var showRitual = ProcessInfo.processInfo.arguments.contains("-debug-ritual")

    var body: some Scene {
        WindowGroup {
            ZStack {
                HomeView().id(palette)
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-debug-widget") { WidgetPreviewDebug().zIndex(3) }
                #endif
                if showSplash {
                    SplashView { withAnimation(.easeInOut(duration: 0.45)) { showSplash = false; showRitual = true } }
                        .transition(.opacity).zIndex(1)
                }
                if showRitual {
                    RitualView { withAnimation(.easeInOut(duration: 0.45)) { showRitual = false } }
                        .transition(.opacity).zIndex(2)
                }
            }
            .preferredColorScheme(.dark)
            .onAppear { Palettes.settleIcon() }
        }
        .modelContainer(for: [Habit.self, HabitLog.self, DayTask.self, StepLog.self, SavedItem.self, Roadmap.self, RoadmapStep.self])
    }
}

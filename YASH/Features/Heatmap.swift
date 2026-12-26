import SwiftUI

/// One square per day of the month (31 in a 31-day month). Read-only: only the check for today records a day,
/// so a day that was never entered stays empty.
struct Heatmap: View {
    let habit: Habit
    var tint: Color
    var skin: Skin = .light
    var columns: Int = 16
    /// Line the first of the month up under its weekday (a calendar-style grid).
    var alignToWeek: Bool = false
    /// M T W T F S S above the boxes (only when the grid is laid out like a calendar).
    var showWeekdays: Bool = true
    /// When set, past days (and today) become buttons so a forgotten day can be ticked, or a wrong tick removed.
    var onTapDay: ((Date) -> Void)? = nil
    private var grid: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 3), count: columns) }
    private var leadingBlanks: Int {
        guard alignToWeek, let first = HabitLogic.monthDays(containing: Date()).first else { return 0 }
        return (Calendar.current.component(.weekday, from: first) - 2 + 7) % 7      // weeks start on Monday
    }

    var body: some View {
        let today = HabitLogic.startOfDay(Date())
        let days = HabitLogic.monthDays(containing: today)
        let done = habit.doneDays, plan = habit.plan
        VStack(spacing: 4) {
        if alignToWeek && showWeekdays {
            LazyVGrid(columns: grid, spacing: 3) {
                ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { _, d in
                    Text(d).font(Theme.font(10, .bold)).foregroundStyle(skin.sub)
                }
            }
        }
        LazyVGrid(columns: grid, spacing: 3) {
            ForEach(0..<leadingBlanks, id: \.self) { _ in Color.clear.aspectRatio(1, contentMode: .fit) }
            ForEach(days, id: \.self) { day in
                let isDone = done.contains(day), isToday = day == today, future = day > today
                let planned = day >= HabitLogic.startOfDay(habit.createdAt)      // days since you started: ticked or crossed, in order
                Group {
                    if let onTapDay, !future {
                        Button { onTapDay(day) } label: {
                            square(isDone: isDone, isToday: isToday, future: future, planned: planned, editing: onTapDay != nil).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    } else {
                        square(isDone: isDone, isToday: isToday, future: future, planned: planned, editing: onTapDay != nil)
                    }
                }
                    .aspectRatio(1, contentMode: .fit)
                    .accessibilityElement()
                    .accessibilityLabel(day.formatted(.dateTime.month(.wide).day()))
                    .accessibilityValue(isDone ? "done" : (isToday ? "today, not yet done" : (future ? "coming up" : (planned ? "missed" : "before you started"))))
            }
        }
        }
    }

    /// Same square for every day. Today is the only live one: bright when done, highlighted while waiting.
    /// Earlier days are locked: a done day keeps its tick but dimmed, a day you never ticked is a plain faint square
    /// (no cross, no outline). While "Edit days" is on, past days look tappable again, with crosses for the missed ones.
    @ViewBuilder private func square(isDone: Bool, isToday: Bool, future: Bool, planned: Bool, editing: Bool) -> some View {
        let r = RoundedRectangle(cornerRadius: 4, style: .continuous)
        GeometryReader { g in
            let m = min(g.size.width, g.size.height)
            ZStack {
                if isDone {                                   // ticked: filled, with a tick (earlier days are dimmed and locked)
                    let locked = !isToday && !editing
                    if isToday && !editing {                  // done today: lit in a bright gradient
                        r.fill(LinearGradient(colors: [Color(hex: 0xFFD84D), Color(hex: 0xFF8A1F)], startPoint: .top, endPoint: .bottom)).shadow(color: Color(hex: 0xFF8A1F).opacity(0.6), radius: 4)
                    } else {
                        r.fill(tint.opacity(isToday ? 1 : (locked ? 0.38 : 0.88)))
                    }
                    Image(systemName: "checkmark").font(.system(size: m * 0.55, weight: .heavy)).foregroundStyle((isToday && !editing ? Color.black.opacity(0.6) : skin.onTint).opacity(locked ? 0.55 : 1))
                } else if isToday {                           // today: highlighted, waiting for you
                    r.fill(tint.opacity(0.3))
                    r.strokeBorder(tint, lineWidth: 2)
                } else if future {                            // coming days: border only
                    r.strokeBorder(skin.outline.opacity(0.45), lineWidth: 1.2)
                } else if planned && !editing {               // passed and never ticked: just a plain, disabled square
                    r.fill(skin.empty.opacity(0.5))
                } else if planned {                           // editing: hollow cross so you can see what to fix
                    r.strokeBorder(skin.sub.opacity(0.6), lineWidth: 1.2)
                    Image(systemName: "xmark").font(.system(size: m * 0.42, weight: .semibold)).foregroundStyle(skin.sub.opacity(0.85))
                } else {                                      // before you created the habit
                    r.fill(skin.empty.opacity(0.5))
                }
            }
        }
    }
}

/// Key to the squares, shown on a habit's own screen.
struct HeatmapLegend: View {
    var skin: Skin = .red
    var tint: Color
    var editing = false
    var body: some View {
        let r = RoundedRectangle(cornerRadius: 3, style: .continuous)
        HStack(spacing: 14) {
            item(AnyView(ZStack { r.fill(tint); Image(systemName: "checkmark").font(.system(size: 8, weight: .heavy)).foregroundStyle(skin.onTint) }), "Done")
            if editing {
                item(AnyView(ZStack { r.strokeBorder(skin.sub.opacity(0.6), lineWidth: 1.2); Image(systemName: "xmark").font(.system(size: 6, weight: .semibold)).foregroundStyle(skin.sub) }), "Missed")
            } else {
                item(AnyView(ZStack { r.fill(tint.opacity(0.38)); Image(systemName: "checkmark").font(.system(size: 8, weight: .heavy)).foregroundStyle(skin.onTint.opacity(0.55)) }), "Earlier")
            }
            item(AnyView(ZStack { r.fill(tint.opacity(0.3)); r.strokeBorder(tint, lineWidth: 1.6) }), "Today")
            item(AnyView(r.strokeBorder(skin.outline.opacity(0.45), lineWidth: 1.2)), "Coming")
        }
        .font(Theme.font(12, .semibold)).foregroundStyle(skin.sub)
    }
    private func item(_ shape: AnyView, _ label: String) -> some View {
        HStack(spacing: 5) { shape.frame(width: 14, height: 14); Text(label) }
    }
}

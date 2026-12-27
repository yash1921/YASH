import SwiftUI
import SwiftData

/// A small habit tile for seeing many habits at a glance: three per row, with this week as seven dots.
struct CompactHabitCard: View {
    @State private var spark = 0
    let habit: Habit
    var tone: Int
    @Environment(\.modelContext) private var context

    private var weekDays: [Date] {
        var cal = Calendar.current; cal.firstWeekday = 2
        let today = HabitLogic.startOfDay(Date())
        let start = cal.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        let today = HabitLogic.startOfDay(Date())
        let doneToday = habit.isDone(today)
        let streak = HabitLogic.streak(done: habit.doneDays, plan: habit.plan)
        let tint = Theme.pastel(tone)
        NavigationLink(value: habit) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    HabitIcon(stored: habit.emoji, size: 15, color: habit.kind == .bad ? Theme.red : Theme.iconTone(tone)).frame(width: 30, height: 30)
                        .background(.white, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    Spacer(minLength: 2)
                    Button {
                        let was = doneToday; Haptic.done(); withAnimation(.snappy) { habit.toggle(today, in: context) }; Reminders.refresh(context); if !was { spark += 1 }
                    } label: {
                        Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy))
                            .foregroundStyle(doneToday ? Color.black.opacity(0.62) : .white.opacity(0.8))
                            .frame(width: 30, height: 30).background(doneToday ? tint : Color.white.opacity(0.16), in: Circle())
                        .overlay { SparkleBurst(trigger: spark, tint: tint) }
                    }.buttonStyle(.plain)
                    .accessibilityLabel(doneToday ? "Undo today for \(habit.name)" : "Mark \(habit.name) done today")
                }
                Text(habit.name).font(Theme.font(13, .bold)).foregroundStyle(.white).lineLimit(2).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 34, alignment: .topLeading)
                HStack(spacing: 3) {
                    Image(systemName: "flame.fill").font(.system(size: 9, weight: .bold))
                    Text(streak > 0 ? "\(streak)d" : "–").font(Theme.font(11, .bold))
                    Spacer(minLength: 0)
                }.foregroundStyle(tint)
                HStack(spacing: 0) {
                    ForEach(weekDays, id: \.self) { d in
                        let done = habit.isDone(d), isToday = d == today, future = d > today
                        Circle().fill(done ? tint : Color.clear)
                            .overlay(Circle().stroke(done ? tint : .white.opacity(future ? 0.25 : (isToday ? 1 : 0.5)), lineWidth: isToday ? 2 : 1.3))
                            .frame(width: 10, height: 10)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(10)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

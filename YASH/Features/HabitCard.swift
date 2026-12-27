import SwiftUI

/// Compact habit tile: two fit side by side. Only the check records today; the squares are view-only.
struct HabitCard: View {
    @State private var spark = 0
    let habit: Habit
    var showSlot = false
    var tone: Int? = nil                 // position among your habits → its own colour
    @Environment(\.modelContext) private var context

    var body: some View {
        let sk = Skin.of(habit.kind)
        let tint = tone.map { Theme.pastel($0) } ?? sk.tint ?? Theme.accent(habit.colorIndex)
        let squareSkin = sk.softTick
        let today = HabitLogic.startOfDay(Date())
        let doneToday = habit.isDone(today)
        let streak = HabitLogic.streak(done: habit.doneDays, plan: habit.plan)
        let steps = HabitLogic.steps(habit.plan, on: today)
        let monthDone = HabitLogic.monthDays(containing: today).filter { habit.doneDays.contains($0) }.count

        let monthLen = HabitLogic.monthDays(containing: today).count
        NavigationLink(value: habit) {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                HabitIcon(stored: habit.emoji, size: 17, color: habit.kind == .bad ? Theme.red : Theme.iconTone(tone ?? habit.colorIndex)).frame(width: 36, height: 36)
                    .background(.white, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                Spacer(minLength: 4)
                if streak > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill").font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFD84D), Color(hex: 0xFF8A1F)], startPoint: .top, endPoint: .bottom)))
                            .shadow(color: Color(hex: 0xFF8A1F).opacity(doneToday ? 0.7 : 0), radius: 4)
                        Text("\(streak) day\(streak == 1 ? "" : "s")")
                            .foregroundStyle(Color(hex: 0xFFD84D).opacity(doneToday ? 1 : 0.8))
                    }.font(Theme.font(13, doneToday ? .bold : .semibold)).fixedSize().padding(.top, 8)
                    .animation(.snappy, value: doneToday)
                    Spacer(minLength: 4)
                }
                Button {
                    let was = doneToday; Haptic.done(); withAnimation(.snappy) { habit.toggle(today, in: context) }; Reminders.refresh(context); if !was { spark += 1 }
                } label: {
                    Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy))
                        .foregroundStyle(doneToday ? Color.black.opacity(0.62) : sk.sub)
                        .frame(width: 36, height: 36)
                        .background(doneToday ? tint : sk.empty, in: Circle())
                        .overlay { SparkleBurst(trigger: spark, tint: tint) }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(doneToday ? "Undo today for \(habit.name)" : "Mark \(habit.name) done today")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name).font(Theme.font(16)).foregroundStyle(sk.ink).lineLimit(1).minimumScaleFactor(0.85).multilineTextAlignment(.leading)
                // the weekly plan (rest days) and today's task, one row
                HStack(spacing: 10) {
                    Text(planNote).font(Theme.font(12, .semibold)).foregroundStyle(sk.sub).lineLimit(1).minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                }.frame(height: 16)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Heatmap(habit: habit, tint: tint, skin: squareSkin, columns: 7, alignToWeek: true)
            Text("\(monthDone) of \(monthLen) \(habit.kind == .bad ? "resisted" : "days")")
                .font(Theme.font(11, .semibold)).foregroundStyle(sk.sub)
        }
        .padding(11)
        .background(sk.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color(hex: 0xFFD84D).opacity(doneToday ? 1 : 0), lineWidth: 3.5))
        .animation(.easeInOut(duration: 0.35), value: doneToday)
        .shadow(color: .black.opacity(habit.kind == .bad ? 0 : 0.04), radius: 8, y: 2)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    /// Just today's task(s) from the weekly plan; "Rest day" when nothing is planned, nothing when there's no plan.
    private var planNote: String {
        let steps = HabitLogic.steps(habit.plan, on: Date())
        if !steps.isEmpty { return steps.joined(separator: " · ") }
        return habit.plan.isEmpty ? "" : "Rest day"
    }

    private func subtitle(steps: [String]) -> String {
        if !steps.isEmpty {
            return steps.joined(separator: " · ")
        }
        return habit.plan.isEmpty ? "" : "Rest day"
    }
}

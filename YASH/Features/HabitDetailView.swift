import SwiftUI
import SwiftData

struct HabitDetailView: View {
    @Query(sort: \Habit.createdAt) private var allHabits: [Habit]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let habit: Habit
    @State private var editing = false
    @State private var editName = false          // opened by tapping the heading: the name field gets the keyboard
    @State private var confirmDelete = false
    @State private var editingDays = false
    @State private var addDay: Int?
    @State private var newStep = ""

    private static let order = [2, 3, 4, 5, 6, 7, 1]
    private var sk: Skin { Skin.of(habit.kind) }

    var body: some View {
        let tint = sk.tint ?? Theme.accent(habit.colorIndex)
        let pastel = Theme.pastel(allHabits.firstIndex { $0.id == habit.id } ?? 0)
        let squareSkin = sk.softTick
        let today = HabitLogic.startOfDay(Date())
        let month = HabitLogic.monthDays(containing: today)
        let streak = HabitLogic.streak(done: habit.doneDays, plan: habit.plan)
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 14) {
                    HabitIcon(stored: habit.emoji, size: 28).frame(width: 64, height: 64)
                        .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Button { Haptic.tap(); editName = true; editing = true } label: {
                            HStack(spacing: 7) {
                                Text(habit.name).font(Theme.font(24)).foregroundStyle(sk.ink).multilineTextAlignment(.leading)
                                Image(systemName: "pencil").font(.system(size: 14, weight: .semibold)).foregroundStyle(sk.sub)
                            }
                        }.buttonStyle(.plain).accessibilityLabel("Rename \(habit.name)")
                        Text(habit.kind == .good ? "Good habit · \(habit.slot.label)" : "Bad habit · filled = day resisted")
                            .font(Theme.font(14, .semibold)).foregroundStyle(sk.sub)
                    }
                    Spacer()
                    if habit.plan.isEmpty {
                        Button { Haptic.tap(); editing = true } label: {
                            Label("Plan the week", systemImage: "calendar.badge.plus").font(Theme.font(13, .semibold)).foregroundStyle(.white)
                                .padding(.horizontal, 12).frame(height: 34).background(Color.white.opacity(0.16), in: Capsule())
                        }.buttonStyle(.plain)
                    }
                }
                HStack(spacing: 12) {
                    stat("\(streak)", "Day streak", "flame.fill", tint)
                    stat("\(month.filter { habit.doneDays.contains($0) }.count)/\(month.count)", "This month", "calendar", tint)
                    stat("\(habit.doneDays.count)", "All time", "checkmark.seal.fill", tint)
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(today.formatted(.dateTime.month(.wide).year())).font(Theme.font(16)).foregroundStyle(sk.ink)
                        Spacer()
                        Button { Haptic.tap(); withAnimation(.snappy) { editingDays.toggle() } } label: {
                            Label(editingDays ? "Done" : "Edit days", systemImage: editingDays ? "checkmark" : "pencil")
                                .font(Theme.font(13)).foregroundStyle(editingDays ? Theme.onAccent : .white)
                                .padding(.horizontal, 12).frame(height: 30)
                                .background(editingDays ? Color.white : Color.white.opacity(0.16), in: Capsule())
                        }.buttonStyle(.plain)
                    }
                    if editingDays {
                        Text("Tap a past day to tick it, or tap a tick to remove it.").font(Theme.font(12, .medium)).foregroundStyle(sk.sub)
                    }
                    Heatmap(habit: habit, tint: pastel, skin: squareSkin, columns: 7, alignToWeek: true,
                            onTapDay: editingDays ? { day in
                                Haptic.done(); withAnimation(.snappy) { habit.toggle(day, in: context) }; Reminders.refresh(context)
                            } : nil)
                        .frame(maxWidth: 330).frame(maxWidth: .infinity)
                    HeatmapLegend(skin: squareSkin, tint: pastel, editing: editingDays)
                }
                .padding(14).background(sk.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                Button {
                    Haptic.done(); withAnimation(.snappy) { habit.toggle(today, in: context) }; Reminders.refresh(context)
                } label: {
                    Label(habit.isDone(today) ? "Done today" : (habit.kind == .bad ? "I resisted today" : "Mark today done"), systemImage: "checkmark")
                        .font(Theme.font(17)).foregroundStyle(habit.isDone(today) ? tint : sk.onTint).frame(maxWidth: .infinity).frame(height: 52)
                        .background(habit.isDone(today) ? tint.opacity(0.16) : tint, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }.buttonStyle(.plain)
                Text(editingDays ? "Editing past days." : "Tap Edit days to fix a past day.").font(Theme.font(13, .medium)).foregroundStyle(sk.sub)

                todayChecklist(tint: tint, today: today)
                if !habit.plan.isEmpty { weekPlan(tint: tint, today: today) }

                Button { editing = true } label: {
                    Text("Edit").font(Theme.font(17)).foregroundStyle(Theme.red).frame(maxWidth: .infinity).frame(height: 52)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }.buttonStyle(.plain)
                Button { confirmDelete = true } label: { Label("Delete habit", systemImage: "trash").font(Theme.font(16)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 44) }.buttonStyle(.plain).padding(.top, 4)
            }
            .padding(16)
        }
        .background { ZStack { Theme.red; WeatherAmbience() }.ignoresSafeArea() }
        .navigationTitle("Details").navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Theme.red, for: .navigationBar).toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { Haptic.tap(); editName = false; editing = true } label: { Text("Edit").bold() }.tint(.white)
            }
        }
        .sheet(isPresented: $editing) { HabitEditor(habit: habit, focusName: editName) }
        .confirmationDialog("Delete “\(habit.name)” and all its history?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { context.delete(habit); try? context.save(); Reminders.refresh(context); dismiss() }
            Button("Keep it", role: .cancel) {}
        }
    }

    /// Today's details, tickable one by one. Ticking all of them completes the day.
    @ViewBuilder private func todayChecklist(tint: Color, today: Date) -> some View {
        let steps = HabitLogic.steps(habit.plan, on: today)
        if !steps.isEmpty {
            let done = habit.doneSteps(on: today)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Today").font(Theme.font(16)).foregroundStyle(sk.ink)
                    Spacer()
                    Text("\(steps.filter { done.contains($0) }.count)/\(steps.count)").font(Theme.font(14, .semibold)).foregroundStyle(sk.sub)
                }
                ForEach(steps, id: \.self) { step in
                    Button {
                        Haptic.tap(); withAnimation(.snappy) { habit.toggleStep(step, on: today, in: context) }; Reminders.refresh(context)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: done.contains(step) ? "checkmark.circle.fill" : "circle").font(.system(size: 24))
                                .foregroundStyle(done.contains(step) ? tint : sk.sub)
                            Text(step).font(Theme.font(16, .semibold)).foregroundStyle(done.contains(step) ? sk.sub : sk.ink).strikethrough(done.contains(step))
                            Spacer()
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(sk.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    /// The whole week at a glance. Add a detail to any day right here; hold a detail to remove it.
    private func weekPlan(tint: Color, today: Date) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Weekly plan").font(Theme.font(16)).foregroundStyle(sk.ink)
                Spacer()
                if habit.plan.isEmpty { Button("Plan the week") { editing = true }.font(Theme.font(14)).foregroundStyle(.white) }
            }
            if habit.plan.isEmpty {
                Text("This repeats every day. Plan the week to give each day its own details, like wash on Monday and scalp oil on Tuesday.")
                    .font(Theme.font(14, .medium)).foregroundStyle(sk.sub)
            } else {
                ForEach(Self.order, id: \.self) { w in
                    let steps = habit.plan[w] ?? []
                    let isToday = Calendar.current.component(.weekday, from: today) == w
                    HStack(alignment: .top, spacing: 12) {
                        Text(Calendar.current.shortWeekdaySymbols[w - 1]).font(Theme.font(14))
                            .foregroundStyle(isToday ? (Color.white) : sk.sub).frame(width: 36, alignment: .leading).padding(.top, 2)
                        VStack(alignment: .leading, spacing: 4) {
                            if steps.isEmpty { Text("Rest").foregroundStyle(sk.sub.opacity(0.8)) }
                            ForEach(steps, id: \.self) { step in
                                Text("• " + step).foregroundStyle(sk.ink)
                                    .contextMenu { Button("Remove “\(step)”", role: .destructive) { removeStep(step, on: w) } }
                            }
                        }.font(Theme.font(15, .medium))
                        Spacer()
                        Button { newStep = ""; addDay = w } label: { Image(systemName: "plus.circle.fill").font(.system(size: 22)).foregroundStyle(sk.sub) }
                            .buttonStyle(.plain).accessibilityLabel("Add a detail to \(Calendar.current.weekdaySymbols[w - 1])")
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(sk.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .alert(addDay.map { "Add to \(Calendar.current.weekdaySymbols[$0 - 1])" } ?? "Add", isPresented: Binding(get: { addDay != nil }, set: { if !$0 { addDay = nil } })) {
            TextField("e.g. Scalp massage", text: $newStep)
            Button("Add") { addStep() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func addStep() {
        let t = newStep.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let w = addDay, !t.isEmpty else { return }
        var p = habit.plan; p[w, default: []].append(t); habit.plan = p
        try? context.save(); Haptic.done(); Reminders.refresh(context)
    }
    private func removeStep(_ step: String, on w: Int) {
        var p = habit.plan; p[w] = (p[w] ?? []).filter { $0 != step }
        if p[w]?.isEmpty == true { p[w] = nil }
        habit.plan = p; try? context.save()
    }

    private func stat(_ value: String, _ label: String, _ symbol: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(value).font(Theme.font(20)).foregroundStyle(sk.ink)
            Text(label).font(Theme.font(12, .semibold)).foregroundStyle(sk.sub)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(sk.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

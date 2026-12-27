import SwiftUI
import SwiftData

private struct PlanStep: Identifiable, Equatable { var id = UUID(); var text: String }

/// Large "new habit / routine" window. Turn on "Plan the week" to say what happens on each day.
struct HabitEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let habit: Habit?
    var startKind: HabitKind = .good
    var focusName = false

    @State private var name = ""
    @State private var emoji = "sparkles"
    @State private var iconChosen = false
    @State private var autoName = ""                 // the name an icon filled in (replaced by the next icon unless you typed your own)
    @State private var kind: HabitKind = .good
    @State private var slot: TimeSlot = .current()
    @State private var colorIndex = 0
    @State private var planWeek = false
    @State private var plan: [Int: [PlanStep]] = [:]
    @State private var loaded = false
    @FocusState private var nameFocused: Bool
    @State private var nameHint = false

    private static let order = [2, 3, 4, 5, 6, 7, 1]       // Monday first
    private static let icons = HabitIconSet.symbols

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    nameCard
                    kindChooser
                    if kind == .good {
                        row("Time of day") {
                            Picker("", selection: $slot) { ForEach(TimeSlot.allCases) { Text($0.label).tag($0) } }
                                .tint(Theme.coral).labelsHidden()
                        }
                    }
                    planSection
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(habit == nil ? "New Habit" : "Edit Habit").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.foregroundStyle(Theme.coral).bold() }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { tapDone() }.foregroundStyle(Theme.coral).bold() }
            }
            .onAppear { load(); if focusName { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { nameFocused = true } } }
        }
        .presentationDetents([.large]).presentationBackground(Theme.bg)
    }

    /// Two big choices instead of a cramped segmented control.
    private var kindChooser: some View {
        HStack(spacing: 10) {
            kindOption(.good, "Build a habit", "Do it more", "arrow.up.forward.circle")
            kindOption(.bad, "Quit a habit", "Do it less", "xmark.circle")
        }
    }
    private func kindOption(_ k: HabitKind, _ title: String, _ sub: String, _ icon: String) -> some View {
        let on = kind == k
        return Button { Haptic.tap(); withAnimation(.snappy) { kind = k } } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon).font(.system(size: 24, weight: .regular))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(Theme.font(16))
                    Text(sub).font(Theme.font(12, .medium)).opacity(0.75)
                }
            }
            .foregroundStyle(on ? Theme.onAccent : .white)
            .frame(maxWidth: .infinity, alignment: .leading).padding(16)
            .background(on ? Color.white : Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }

    private var nameCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                HabitIcon(stored: emoji, size: 26).frame(width: 56, height: 56)
                    .background(Theme.empty, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                TextField(kind == .good ? "e.g. Hair care routine" : "e.g. Scrolling in bed", text: $name)
                    .font(Theme.font(19)).submitLabel(.done).focused($nameFocused)
                    .onChange(of: name) { _, v in
                        nameHint = false
                        if !iconChosen, let s = HabitIconSet.suggest(for: v) { emoji = s }      // icon follows what you type
                    }
            }
            if nameHint {
                Text("Give it a name first, e.g. “Hair care routine”.").font(Theme.font(14, .semibold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Self.icons, id: \.self) { e in
                        let on = HabitIconSet.symbol(for: emoji) == e
                        HabitIcon(stored: e, size: 17, color: on ? Theme.onAccent : .white)
                            .frame(width: 42, height: 42)
                            .background(on ? Color.white : Theme.empty, in: Circle())
                            .onTapGesture {
                                Haptic.tap(); emoji = e; iconChosen = true
                                if let t = HabitIconSet.title(for: e), name.trimmingCharacters(in: .whitespaces).isEmpty || name == autoName { name = t; autoName = t }
                            }
                    }
                }
            }
        }
        .padding(14).background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var planSection: some View {
        VStack(spacing: 12) {
            row("Plan the week") {
                Toggle("", isOn: $planWeek.animation()).labelsHidden().tint(Theme.deep)
            }
            if planWeek {
                Text("Add what you do on each day. A day with nothing is a rest day.")
                    .font(Theme.font(14, .medium)).foregroundStyle(Theme.sub).frame(maxWidth: .infinity, alignment: .leading)
                ForEach(Self.order, id: \.self) { w in dayCard(w) }
            } else {
                Text("Off: the habit repeats every day.").font(Theme.font(14, .medium)).foregroundStyle(Theme.sub).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func dayCard(_ w: Int) -> some View {
        let steps = plan[w] ?? []
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(Calendar.current.weekdaySymbols[w - 1]).font(Theme.font(17)).foregroundStyle(Theme.ink)
                Spacer()
                if steps.isEmpty { Text("Rest day").font(Theme.font(13, .semibold)).foregroundStyle(Theme.sub) }
            }
            ForEach(steps) { step in
                HStack {
                    TextField("e.g. Wash hair", text: binding(w, step.id)).font(Theme.font(16, .medium))
                    Button { plan[w]?.removeAll { $0.id == step.id } } label: { Image(systemName: "minus.circle.fill").foregroundStyle(Theme.sub.opacity(0.6)) }
                        .buttonStyle(.plain).accessibilityLabel("Remove detail")
                }
                .padding(.horizontal, 12).frame(height: 44).background(Theme.empty.opacity(0.6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Button { plan[w, default: []].append(PlanStep(text: "")) } label: {
                Label("Add detail", systemImage: "plus").font(Theme.font(15)).foregroundStyle(Theme.coral)
            }.buttonStyle(.plain)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func binding(_ w: Int, _ id: UUID) -> Binding<String> {
        Binding(get: { plan[w]?.first { $0.id == id }?.text ?? "" },
                set: { v in if let i = plan[w]?.firstIndex(where: { $0.id == id }) { plan[w]?[i].text = v } })
    }

    private func row<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        HStack {
            Text(title).font(Theme.font(16, .semibold)).foregroundStyle(Theme.sub)
            Spacer(minLength: 12)
            content()
        }
        .padding(.horizontal, 16).frame(minHeight: 56)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func load() {
        guard !loaded else { return }; loaded = true
        guard let h = habit else { kind = startKind; colorIndex = Int.random(in: 0..<Theme.palette.count); slot = .current(); return }
        iconChosen = true; name = h.name; emoji = HabitIconSet.symbol(for: h.emoji); kind = h.kind; slot = h.slot; colorIndex = h.colorIndex
        planWeek = !h.plan.isEmpty
        plan = h.plan.mapValues { $0.map { PlanStep(text: $0) } }
    }

    private func tapDone() {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            nameHint = true; nameFocused = true
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        } else { save() }
    }

    private func save() {
        let cleaned: [Int: [String]] = planWeek ? plan.compactMapValues { steps in
            let s = steps.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            return s.isEmpty ? nil : s
        } : [:]
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let icon = emoji.isEmpty ? "sparkles" : emoji
        if let h = habit {
            h.name = title; h.emoji = icon; h.kind = kind; h.slot = slot; h.colorIndex = colorIndex; h.plan = cleaned
        } else {
            let h = Habit(name: title, emoji: icon, kind: kind, slot: slot, colorIndex: colorIndex, plan: cleaned)
            let mine = ((try? context.fetch(FetchDescriptor<Habit>())) ?? []).filter { $0.kind == kind }
            h.sortOrder = (mine.map(\.sortOrder).max() ?? -1) + 1          // new habits go last in your sequence
            context.insert(h)
        }
        try? context.save(); Haptic.done()
        Task { await Reminders.requestAuthorization(); Reminders.refresh(context) }
        dismiss()
    }
}

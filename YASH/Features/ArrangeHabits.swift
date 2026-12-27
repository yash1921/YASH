import SwiftUI
import SwiftData

/// Drag habits into the order you want to do them. Within each time of day, the list order is the order on the home screen.
struct ArrangeHabitsSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let kind: HabitKind
    @Query private var all: [Habit]
    @State private var groups: [(title: String, items: [Habit])] = []
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups.indices, id: \.self) { g in
                    Section {
                        ForEach(groups[g].items) { h in
                            HStack(spacing: 12) {
                                HabitIcon(stored: h.emoji, size: 18).frame(width: 36, height: 36)
                                    .background(Theme.empty, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                Text(h.name).font(Theme.font(17, .semibold)).foregroundStyle(.white)
                            }
                            .listRowBackground(Theme.card)
                        }
                        .onMove { from, to in move(g, from, to) }
                    } header: {
                        if !groups[g].title.isEmpty { Text(groups[g].title.uppercased()).font(Theme.font(12, .heavy)).tracking(1.2).foregroundStyle(Theme.sub) }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Arrange habits").navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .top) {
                Text("Hold the handle on the right and drag. Habits you do first go on top.")
                    .font(Theme.font(14, .medium)).foregroundStyle(Theme.sub).multilineTextAlignment(.center).padding(.horizontal, 20).padding(.vertical, 8)
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.foregroundStyle(Theme.coral).bold() } }
            .onAppear(perform: load)
        }
        .presentationDetents([.large]).presentationBackground(Theme.bg).preferredColorScheme(.dark)
    }

    private func load() {
        guard !loaded else { return }; loaded = true
        let mine = all.filter { $0.kind == kind }.sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
        if kind == .bad { groups = [("", mine)]; return }
        groups = TimeSlot.allCases.compactMap { s in
            let items = mine.filter { $0.slot == s }
            return items.isEmpty ? nil : (s.label, items)
        }
    }

    private func move(_ g: Int, _ from: IndexSet, _ to: Int) {
        groups[g].items.move(fromOffsets: from, toOffset: to)
        var n = 0
        for grp in groups { for h in grp.items { h.sortOrder = n; n += 1 } }
        try? context.save(); Haptic.tap()
    }
}

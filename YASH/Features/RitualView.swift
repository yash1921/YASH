import SwiftUI

/// Shown right after "Let's go": the morning ritual, the few things to do first thing after waking up.
/// Every line can be edited, ticked, removed (with a confirmation) or added to. A "Go ahead" button
/// fades in after a few seconds, so the list gets read before the app opens.
struct RitualView: View {
    var quick = false                 // opened from the home screen: no wait, closes with "Done"
    let onDone: () -> Void
    @AppStorage("yash.ritual.ticks") private var tickStore = ""       // first line is the day, then the steps ticked that day
    @AppStorage("yash.ritual") private var stored = RitualView.defaults.joined(separator: "\n")
    @State private var items: [Item] = []
    @State private var showGo = false
    @State private var removing: Item?
    @FocusState private var focus: UUID?

    struct Item: Identifiable, Equatable { var id = UUID(); var text: String }
    static let defaults = [
        "Drink 1 litre of water",
        "Make your bed",
        "Radha Naam Jap",
        "Manifestation",
        "Gratitude: three things you're thankful for",
    ]

    var body: some View {
        ZStack {
            Theme.red.ignoresSafeArea()
            WeatherAmbience().ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                // title and date sit above the card; the card holds the line, the count and the steps
                VStack(alignment: .leading, spacing: 4) {
                    Text("Morning ritual").font(Theme.font(34, .heavy)).foregroundStyle(.white)
                    Text(Date().formatted(.dateTime.day().month(.wide))).font(Theme.font(15, .semibold)).foregroundStyle(.white.opacity(0.75))
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6).padding(.top, 8)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("First thing, as soon as you wake up.").font(Theme.font(14, .medium)).foregroundStyle(.white.opacity(0.8))
                            Spacer(minLength: 8)
                            Text("\(items.filter { isTicked($0.text) }.count)/\(items.count)").font(Theme.font(13, .semibold)).foregroundStyle(.white.opacity(0.8))
                        }.padding(.bottom, 4)
                        ForEach($items) { $item in row($item) }
                        Button { Haptic.tap(); addItem() } label: {
                            Label("Add", systemImage: "plus").font(Theme.font(13)).frame(maxWidth: .infinity)
                        }.buttonStyle(.plain).foregroundStyle(.white.opacity(0.8)).padding(.vertical, 8)
                    }
                    .padding(12).frame(maxWidth: .infinity, alignment: .topLeading)
                    .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.7), lineWidth: 1))
                    .padding(.top, 8).padding(.bottom, 12)
                }
                VStack(spacing: 6) {
                if showGo || quick {
                    Button { Haptic.press(); save(); onDone() } label: {
                        Text(quick ? "Done" : "Go ahead").font(Theme.font(18, .heavy)).foregroundStyle(Theme.red)
                            .frame(maxWidth: .infinity).frame(height: 56).background(.white, in: Capsule())
                    }.buttonStyle(.plain).transition(.opacity.combined(with: .move(edge: .bottom)))
                } else {
                    Color.clear.frame(height: 56)
                }
                if !quick {
                    Button { Haptic.tap(); save(); onDone() } label: {
                        Text("Skip").font(Theme.font(16, .bold)).foregroundStyle(.white.opacity(0.85)).frame(maxWidth: .infinity).frame(height: 40)
                    }.buttonStyle(.plain).accessibilityLabel("Skip the morning ritual")
                }
                }
            }
            .padding(.horizontal, 16).padding(.top, 20).padding(.bottom, 26)
        }
        .confirmationDialog("Remove this step?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            Button("Remove", role: .destructive) { if let r = removing { withAnimation(.snappy) { items.removeAll { $0.id == r.id } }; save() } }
            Button("Keep", role: .cancel) {}
        } message: { Text(removing?.text ?? "") }
        .onAppear {
            if items.isEmpty { items = stored.split(separator: "\n").map { Item(text: String($0)) } }
            if !quick { DispatchQueue.main.asyncAfter(deadline: .now() + 6) { withAnimation(.easeOut(duration: 0.5)) { showGo = true } } }
        }
        .onChange(of: items) { _, _ in save() }
    }

    private func row(_ item: Binding<Item>) -> some View {
        let id = item.wrappedValue.id, text = item.wrappedValue.text, on = isTicked(text)
        return HStack(spacing: 12) {
            Button {
                Haptic.done(); withAnimation(.snappy) { toggleTick(text) }
            } label: {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 26)).foregroundStyle(on ? .white : .white.opacity(0.6))
            }.buttonStyle(.plain).accessibilityLabel(on ? "Mark not done" : "Mark done")
            TextField("Step", text: item.text, axis: .vertical).focused($focus, equals: id)
                .font(Theme.font(17, .semibold)).foregroundStyle(.white).tint(.white)
                .strikethrough(on, color: .white.opacity(0.7)).opacity(on ? 0.7 : 1)
            Button { Haptic.tap(); removing = item.wrappedValue } label: {
                Image(systemName: "minus.circle").font(.system(size: 20)).foregroundStyle(.white.opacity(0.5))
            }.buttonStyle(.plain).accessibilityLabel("Remove step")
        }
        .padding(.horizontal, 12).padding(.vertical, 11)
        .background(Theme.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private static var dayKey: String { Date().formatted(.iso8601.year().month().day()) }
    private var tickedToday: [String] {
        let lines = tickStore.components(separatedBy: "\n")
        return lines.first == Self.dayKey ? Array(lines.dropFirst()) : []
    }
    private func isTicked(_ s: String) -> Bool { tickedToday.contains(s) }
    private func toggleTick(_ s: String) {
        var l = tickedToday
        if let i = l.firstIndex(of: s) { l.remove(at: i) } else { l.append(s) }
        tickStore = ([Self.dayKey] + l).joined(separator: "\n")
    }

    private func addItem() {
        let n = Item(text: "")
        withAnimation(.snappy) { items.append(n) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { focus = n.id }
    }

    private func save() {
        stored = items.map { $0.text.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

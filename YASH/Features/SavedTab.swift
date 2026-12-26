import SwiftUI
import SwiftData

/// Links to come back to, sorted by what they are for. Paste a link (or, once the share extension is added, share to YASH).
struct SavedTab: View {
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Query(sort: \SavedItem.createdAt, order: .reverse) private var all: [SavedItem]
    @State private var filter: SavedCategory?
    @State private var toDelete: SavedItem?

    private var shown: [SavedItem] { all.filter { filter == nil || $0.category == filter } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saved").font(Theme.font(24)).foregroundStyle(Theme.ink)
                    let left = all.filter { !$0.done }.count
                    Text(all.isEmpty ? "Nothing saved yet." : "\(left) to watch or read").font(Theme.font(15, .semibold)).foregroundStyle(Theme.sub)
                }
                Spacer()
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip(nil, "All")
                    ForEach(SavedCategory.allCases) { chip($0, $0.label) }
                }
            }.scrollClipDisabled()

            if shown.isEmpty {
                Text("Copy a link from Instagram or YouTube, tap +, and it's saved here. Put it under Motivation, Fitness and so on.")
                    .font(Theme.font(15, .medium)).foregroundStyle(Theme.sub).padding(.vertical, 20)
            }
            VStack(spacing: 8) { ForEach(shown) { row($0) } }
        }
        .confirmationDialog("Remove this link?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }), titleVisibility: .visible) {
            Button("Remove", role: .destructive) { if let t = toDelete { context.delete(t); try? context.save() }; toDelete = nil }
            Button("Cancel", role: .cancel) { toDelete = nil }
        }
    }

    private func chip(_ c: SavedCategory?, _ title: String) -> some View {
        let on = filter == c
        return Button { Haptic.tap(); withAnimation(.snappy) { filter = c } } label: {
            HStack(spacing: 5) {
                if let c { Image(systemName: c.symbol).font(.system(size: 12, weight: .bold)) }
                Text(title).font(Theme.font(14))
            }
            .foregroundStyle(on ? Theme.onAccent : Theme.ink).padding(.horizontal, 14).frame(height: 38)
            .background(on ? Theme.coral : Theme.card, in: Capsule())
        }.buttonStyle(.plain)
    }

    private func row(_ item: SavedItem) -> some View {
        HStack(spacing: 12) {
            Button { Haptic.tap(); item.done.toggle(); try? context.save() } label: {
                Image(systemName: item.done ? "checkmark.circle.fill" : "circle").font(.system(size: 26))
                    .foregroundStyle(item.done ? Theme.coral : Theme.sub.opacity(0.6))
            }.buttonStyle(.plain).accessibilityLabel(item.done ? "Mark not watched" : "Mark watched")

            Button { if let u = item.url { openURL(u) } } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title).font(Theme.font(16, .semibold)).foregroundStyle(item.done ? Theme.sub : Theme.ink)
                        .strikethrough(item.done).lineLimit(2).multilineTextAlignment(.leading)
                    HStack(spacing: 6) {
                        Image(systemName: item.source.symbol)
                        Text(item.source.label)
                        Text("·")
                        Text(item.category.label)
                    }.font(Theme.font(12, .semibold)).foregroundStyle(Theme.sub)
                }
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)

            Menu {
                ForEach(SavedCategory.allCases) { c in
                    Button { item.category = c; try? context.save() } label: { Label(c.label, systemImage: c.symbol) }
                }
                Divider()
                Button("Remove", role: .destructive) { toDelete = item }
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.sub).frame(width: 34, height: 34)
            }
        }
        .padding(14).background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct SavedAddSheet: View {
    var startCategory: SavedCategory?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var title = ""
    @State private var category: SavedCategory = .other
    @State private var touchedCategory = false
    @FocusState private var focus: Bool

    private var valid: Bool { SavedLink.url(from: link) != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Link").font(Theme.font(14)).foregroundStyle(Theme.sub)
                        HStack {
                            TextField("Paste an Instagram or YouTube link", text: $link).focused($focus)
                                .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                            PasteButton(payloadType: String.self) { strings in
                                if let s = strings.first { link = s.trimmingCharacters(in: .whitespacesAndNewlines); autofill() }
                            }.labelStyle(.iconOnly).tint(Theme.coral)
                        }
                        .font(Theme.font(16, .medium)).padding(14)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Name (optional)").font(Theme.font(14)).foregroundStyle(Theme.sub)
                        TextField(valid ? SavedLink.defaultTitle(for: link) : "e.g. Morning mobility video", text: $title)
                            .font(Theme.font(16, .medium)).padding(14)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Put it under").font(Theme.font(14)).foregroundStyle(Theme.sub)
                        FlowRow(spacing: 8) {
                            ForEach(SavedCategory.allCases) { c in
                                Button { Haptic.tap(); category = c; touchedCategory = true } label: {
                                    Label(c.label, systemImage: c.symbol).font(Theme.font(14))
                                        .foregroundStyle(category == c ? Theme.onAccent : Theme.ink).padding(.horizontal, 14).frame(height: 40)
                                        .background(category == c ? Theme.coral : Theme.card, in: Capsule())
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    Button { save() } label: {
                        Text(valid ? "Save" : "Paste a link first").font(Theme.font(17)).foregroundStyle(Theme.onAccent)
                            .frame(maxWidth: .infinity).frame(height: 54)
                            .background(valid ? Theme.coral : Theme.sub.opacity(0.5), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }.buttonStyle(.plain).disabled(!valid)
                }.padding(20)
            }
            .background(Theme.bg)
            .navigationTitle("Save a link").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.foregroundStyle(Theme.coral) } }
            .onChange(of: link) { _, _ in autofill() }
            .onAppear { if let c = startCategory { category = c; touchedCategory = true }; focus = true }
        }
        .presentationDetents([.medium, .large]).presentationBackground(Theme.bg)
    }

    private func autofill() { if !touchedCategory && valid { category = SavedLink.defaultCategory(for: link) } }

    private func save() {
        guard valid else { return }
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let item = SavedItem(urlString: link.trimmingCharacters(in: .whitespacesAndNewlines),
                             title: t.isEmpty ? SavedLink.defaultTitle(for: link) : t, category: category)
        context.insert(item); try? context.save(); Haptic.done(); dismiss()
    }
}

/// Simple wrapping row of chips.
struct FlowRow<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: Content
    var body: some View { _FlowLayout(spacing: spacing) { content } }
}
private struct _FlowLayout: Layout {
    var spacing: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320; var x: CGFloat = 0, y: CGFloat = 0, h: CGFloat = 0
        for s in subviews { let z = s.sizeThatFits(.unspecified); if x + z.width > w { x = 0; y += h + spacing; h = 0 }; x += z.width + spacing; h = max(h, z.height) }
        return CGSize(width: w, height: y + h)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, h: CGFloat = 0
        for s in subviews { let z = s.sizeThatFits(.unspecified); if x + z.width > b.maxX { x = b.minX; y += h + spacing; h = 0 }; s.place(at: CGPoint(x: x, y: y), proposal: .unspecified); x += z.width + spacing; h = max(h, z.height) }
    }
}

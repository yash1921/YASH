import SwiftUI
import SwiftData
import QuickLook
import UniformTypeIdentifiers

/// The Roadmaps tab: everything you are learning, one card each.
struct RoadmapList: View {
    let roadmaps: [Roadmap]
    var onAdd: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            ForEach(roadmaps) { r in
                NavigationLink(value: r) { RoadmapCard(roadmap: r) }.buttonStyle(.plain)
            }
            if roadmaps.isEmpty {
                Text("Tap + to start a roadmap.").font(Theme.font(15, .medium)).foregroundStyle(Theme.sub)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
            }
        }
        .padding(.top, 6)
    }
}

struct DeadlineChip: View {
    let roadmap: Roadmap
    var onCard = true
    var body: some View {
        if !roadmap.finished, let d = roadmap.daysLeft {
            let ink = Color(red: 0.14, green: 0.11, blue: 0.12)
            let (text, symbol, fg, bg): (String, String, Color, Color) = {
                if d < 0 { return ("Overdue \(-d)d", "exclamationmark.circle.fill", .white, Color(red: 0.78, green: 0.22, blue: 0.2)) }
                if d == 0 { return ("Ends today", "clock.fill", ink, .white) }
                if d <= 7 { return ("Ends in \(d) day\(d == 1 ? "" : "s")", "clock.fill", ink, .white) }
                return ("\(d) days left", "calendar", onCard ? ink.opacity(0.7) : .white, onCard ? ink.opacity(0.08) : Color.white.opacity(0.16))
            }()
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 11, weight: .bold))
                Text(text).font(Theme.font(12, .bold)).lineLimit(1).fixedSize()
            }
            .foregroundStyle(fg).padding(.horizontal, 10).padding(.vertical, 6).background(bg, in: Capsule())
        }
    }
}

extension Roadmap {
    /// "26 Dec – 20 Jan", or just the start when there is no end date.
    var dateRange: String {
        let f = Date.FormatStyle().day().month(.abbreviated)
        if let e = endDate { return "\(startDate.formatted(f)) – \(e.formatted(f))" }
        return "From \(startDate.formatted(f))"
    }
}

struct RoadmapCard: View {
    let roadmap: Roadmap

    var body: some View {
        let n = roadmap.steps.count, done = roadmap.doneCount
        VStack(alignment: .leading, spacing: 14) {
            // icon, with the title right beside it
            HStack(alignment: .center, spacing: 14) {
                RoadmapGlyph(icon: roadmap.shownIcon, size: 30, color: Theme.red)
                    .frame(width: 68, height: 68)
                    .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                Text(roadmap.title).font(Theme.font(24, .heavy)).foregroundStyle(.white).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            HStack(spacing: 4) {
                Image(systemName: "number").font(.system(size: 10, weight: .heavy))
                Text(roadmap.shownTag).font(Theme.font(12, .bold)).lineLimit(1)
            }
            .foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 5)
            .background(.white.opacity(0.2), in: Capsule())
            HStack(alignment: .center, spacing: 6) {
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    if roadmap.finished {
                        Image(systemName: "trophy.fill").font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                        Text("All \(n) learned").font(Theme.font(16, .bold)).foregroundStyle(.white)
                    } else {
                        Text("\(done)").font(Theme.font(34, .heavy)).foregroundStyle(.white).contentTransition(.numericText())
                        Text("of \(n) learned").font(Theme.font(15, .semibold)).foregroundStyle(.white.opacity(0.75))
                    }
                }
                Spacer(minLength: 0)
                // tap anywhere on the card to open; this is the "go ahead" cue
                Image(systemName: "arrow.right").font(.system(size: 17, weight: .heavy)).foregroundStyle(Theme.red)
                    .frame(width: 46, height: 46).background(.white, in: Circle())
                    .shadow(color: .black.opacity(0.15), radius: 6, y: 2).accessibilityHidden(true)
            }
            // thin progress track
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.18))
                    Capsule().fill(.white).frame(width: max(roadmap.steps.isEmpty ? 0 : 6, g.size.width * roadmap.progress))
                }
            }.frame(height: 6)
            HStack(alignment: .bottom, spacing: 10) {
                dateBlock("START", roadmap.startDate)
                Image(systemName: "arrow.right").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.5)).padding(.bottom, 4)
                dateBlock("END", roadmap.endDate)
                Spacer(minLength: 8)
                DeadlineChip(roadmap: roadmap, onCard: false)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [.white.opacity(0.15), .white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .background { RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.ultraThinMaterial).opacity(0.18) }
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8))
    }

    private func dateBlock(_ label: String, _ date: Date?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(Theme.font(10, .bold)).tracking(1.2).foregroundStyle(.white.opacity(0.7))
            Text(date.map { $0.formatted(.dateTime.day().month(.abbreviated)) } ?? "Not set")
                .font(Theme.font(14, .bold)).foregroundStyle(date == nil ? Theme.sub : .white)
        }
    }
}

/// A small picture of the roadmap path for the list card: one dot per step (or a few markers when there are many).
struct RoadmapLine: View {
    let done: Int
    let total: Int
    let tone: Color
    var body: some View {
        Canvas { ctx, size in
            guard total > 0 else { return }
            let y = size.height / 2, left: CGFloat = 8, right = size.width - 14
            let f = CGFloat(done) / CGFloat(total)
            let headX = left + (right - left) * f
            var base = Path(); base.move(to: CGPoint(x: left, y: y)); base.addLine(to: CGPoint(x: right, y: y))
            ctx.stroke(base, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [0.1, 6]))
            if done > 0 {
                var solid = Path(); solid.move(to: CGPoint(x: left, y: y)); solid.addLine(to: CGPoint(x: headX, y: y))
                ctx.stroke(solid, with: .color(tone), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            }
            let stops = min(total, 14)                                    // up to 14 dots; more steps just share them
            for i in 0...stops {
                let x = left + (right - left) * CGFloat(i) / CGFloat(stops)
                let reached = x <= headX + 0.5
                let r: CGFloat = i == stops ? 0 : 4.5
                if r > 0 {
                    let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                    if reached { ctx.fill(Path(ellipseIn: rect), with: .color(tone)) }
                    else { ctx.stroke(Path(ellipseIn: rect.insetBy(dx: 0.7, dy: 0.7)), with: .color(.white.opacity(0.55)), lineWidth: 1.4) }
                }
            }
            // the head: a bigger bead where you are, and the flag at the end
            if done > 0 && done < total { ctx.fill(Path(ellipseIn: CGRect(x: headX - 6, y: y - 6, width: 12, height: 12)), with: .color(.white)) }
            if let flag = ctx.resolveSymbol(id: "flag") { ctx.draw(flag, at: CGPoint(x: size.width - 7, y: y)) }
        } symbols: {
            Image(systemName: done >= total && total > 0 ? "trophy.fill" : "flag.checkered").font(.system(size: 14, weight: .bold))
                .foregroundStyle(done >= total && total > 0 ? tone : Color.white.opacity(0.85)).tag("flag")
        }
        .accessibilityHidden(true)
    }
}

/// A roadmap's icon: one of the built-in symbols, or any emoji you typed.
struct RoadmapGlyph: View {
    let icon: String
    var size: CGFloat = 22
    var color: Color = Theme.onAccent
    var body: some View {
        if UIImage(systemName: icon) != nil {
            Image(systemName: icon).font(.system(size: size, weight: .bold)).foregroundStyle(color)
        } else {
            Text(icon).font(.system(size: size + 4))
        }
    }
}

/// Pick an icon: a card on top for your own emoji, then every built-in icon in a grid (no scrolling).
struct RoadmapIconPicker: View {
    @Binding var selection: String
    @State private var custom = ""
    private var isCustom: Bool { !RoadmapIcons.options.contains(selection) }
    private let cols = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)

    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(isCustom ? Color.white : Color.white.opacity(0.16)).frame(width: 48, height: 48)
                    if isCustom { RoadmapGlyph(icon: selection, size: 20) }
                    else { Image(systemName: "plus").font(.system(size: 18, weight: .bold)).foregroundStyle(.white) }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your own emoji").font(Theme.font(16, .bold)).foregroundStyle(Theme.ink)
                    Text("Tap the box and pick any emoji").font(Theme.font(12, .medium)).foregroundStyle(Theme.sub)
                }
                Spacer(minLength: 6)
                TextField("😀", text: $custom)
                    .multilineTextAlignment(.center).font(.system(size: 24)).tint(.white)
                    .frame(width: 64, height: 44)
                    .background(Color.white.opacity(0.14), in: Capsule())
                    .onChange(of: custom) { _, new in
                        if let first = new.first(where: { $0.isEmoji }) { custom = String(first); selection = String(first) }
                        else if !new.isEmpty { custom = "" }
                    }
                    .onAppear { if isCustom { custom = selection } }
                    .accessibilityLabel("Your own emoji icon")
            }
            .padding(16).frame(maxWidth: .infinity)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            LazyVGrid(columns: cols, spacing: 16) {
                ForEach(RoadmapIcons.options, id: \.self) { o in
                    let on = o == selection
                    Button { Haptic.tap(); selection = o; custom = "" } label: {
                        Image(systemName: o).font(.system(size: 28, weight: .bold)).foregroundStyle(on ? Theme.onAccent : Theme.ink)
                            .frame(maxWidth: .infinity).aspectRatio(1, contentMode: .fit)
                            .background(on ? Color.white : Theme.card, in: Circle())
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}

private extension Character {
    var isEmoji: Bool { unicodeScalars.first.map { $0.properties.isEmojiPresentation || ($0.properties.isEmoji && $0.value > 0x238C) } ?? false }
}

struct TagPill: View {
    let text: String
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "number").font(.system(size: 10, weight: .heavy))
            Text(text).font(Theme.font(12, .bold)).lineLimit(1)
        }
        .foregroundStyle(Theme.ink).padding(.horizontal, 9).padding(.vertical, 4)
        .background(Color.white.opacity(0.18), in: Capsule())
    }
}

private struct Line: Shape {
    func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: 0, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY)); return p }
}

/// The roadmap itself: a straight numbered path, one stop per thing to learn. Tap a stop when you have learned it.
struct RoadmapDetailView: View {
    @Bindable var roadmap: Roadmap
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var pulse = false
    @State private var resourceStep: RoadmapStep?
    @State private var editIcon = false
    @State private var celebrate = false


    var body: some View {
        let steps = roadmap.ordered
        ZStack {
            Theme.red.ignoresSafeArea()
            WeatherAmbience()
            ScrollViewReader { proxy in
              VStack(spacing: 0) {
                // the header stays put; only the steps scroll underneath it
                header(steps).padding(.horizontal, 16).padding(.bottom, 10)
                ScrollView {
                    path(steps).padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 40)
                }
                .contentMargins(.trailing, 6, for: .scrollIndicators)      // the scroll bar sits in from the screen edge
                .scrollIndicators(.visible)
                .scrollIndicatorsFlash(onAppear: true)
                .onAppear {
                    // land on the step you are on: jump straight there (no scrolling for you), then settle once the layout is final
                    let target = ProcessInfo.processInfo.arguments.contains("-debug-rmend") ? roadmap.ordered.last?.id : roadmap.next?.id
                    guard let id = target else { return }
                    DispatchQueue.main.async { proxy.scrollTo(id, anchor: .center) }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { proxy.scrollTo(id, anchor: .center) }
                }
              }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .overlay {
            if celebrate { RoadmapCelebration(roadmap: roadmap) { withAnimation(.easeOut(duration: 0.25)) { celebrate = false } }.transition(.opacity) }
        }
        .sheet(item: $resourceStep) { StepResourcesSheet(step: $0) }
        .sheet(isPresented: $editIcon) {
            VStack(alignment: .leading, spacing: 22) {
                Text("Choose an icon").font(Theme.font(22, .heavy)).foregroundStyle(Theme.ink)
                RoadmapIconPicker(selection: Binding(get: { roadmap.shownIcon }, set: { roadmap.icon = $0; try? context.save() }))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28).padding(.top, 30).padding(.bottom, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .presentationDetents([.height(470), .large]).presentationDragIndicator(.visible).presentationBackground(Theme.bg)
        }
        .confirmationDialog("Delete this roadmap?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete roadmap", role: .destructive) { context.delete(roadmap); try? context.save(); dismiss() }
            Button("Keep it", role: .cancel) {}
        }
    }

    private func header(_ steps: [RoadmapStep]) -> some View {
        VStack(spacing: 14) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left").font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.ink)
                        .frame(width: 40, height: 40).background(Theme.card, in: Circle())
                }.buttonStyle(.plain).accessibilityLabel("Back")
                Spacer()
                Button { confirmDelete = true } label: {
                    Image(systemName: "trash").font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 40, height: 40).background(Theme.card, in: Circle())
                }.buttonStyle(.plain).accessibilityLabel("Delete roadmap")
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 12) {
                    Button { Haptic.tap(); editIcon = true } label: {
                        RoadmapGlyph(icon: roadmap.shownIcon, size: 26)
                            .frame(width: 58, height: 58).background(Color.white, in: Circle())
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "pencil").font(.system(size: 10, weight: .heavy)).foregroundStyle(.white)
                                    .frame(width: 22, height: 22).background(Theme.deep, in: Circle()).offset(x: 4, y: 4)
                            }
                    }.buttonStyle(.plain).accessibilityLabel("Change icon")
                    Spacer(minLength: 8)
                    // start and end sit level with the icon, on the right
                    VStack(alignment: .trailing, spacing: 6) {
                        Label(roadmap.dateRange, systemImage: "calendar").font(Theme.font(13, .semibold)).foregroundStyle(Theme.sub)
                        DeadlineChip(roadmap: roadmap, onCard: false)
                    }
                }
                Text(roadmap.title).font(Theme.font(28, .heavy)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading).padding(.top, 10)
                TagPill(text: roadmap.shownTag)
                VStack(alignment: .leading, spacing: 8) {
                    StepTrack(done: steps.map(\.done))
                    let skipped = StepTrack.skipped(steps.map(\.done))
                    Text(roadmap.finished ? "All \(steps.count) learned" : "\(roadmap.doneCount) of \(steps.count) learned" + (skipped > 0 ? "  ·  \(skipped) skipped" : ""))
                        .font(Theme.font(14, .semibold)).foregroundStyle(Theme.sub)
                }.padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 8)
    }

    /// A straight, numbered path: 1, 2, 3… Stretches you have finished are solid; stretches still ahead are dotted.
    private func path(_ steps: [RoadmapStep]) -> some View {
        let nextID = roadmap.next?.id
        let furthest = steps.lastIndex(where: { $0.done }) ?? -1
        return VStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { i, s in
                row(index: i, step: s, steps: steps, current: s.id == nextID, skipped: !s.done && i < furthest).id(s.id)
            }
            Color.clear.frame(height: 30)
        }
    }

    private let stopTop: CGFloat = 12   // space above the circle, so lines meet its centre
    private let railW: CGFloat = 56

    private func row(index i: Int, step s: RoadmapStep, steps: [RoadmapStep], current: Bool, skipped: Bool) -> some View {
        let before = i > 0 && steps[i - 1].done
        return HStack(alignment: .top, spacing: 14) {
            stop(number: i + 1, step: s, current: current, skipped: skipped, isLast: i == steps.count - 1).frame(width: railW).padding(.top, stopTop)
            card(s, index: i, current: current, skipped: skipped).padding(.top, stopTop + 2).padding(.bottom, 22)
        }
        .background(alignment: .topLeading) {
            VStack(spacing: 0) {
                VLine().stroke(.white.opacity(before ? 0.95 : 0.5), style: lineStyle(solid: before))
                    .frame(height: stopTop + railW / 2).opacity(i == 0 ? 0 : 1)
                VLine().stroke(.white.opacity(s.done ? 0.95 : 0.5), style: lineStyle(solid: s.done))
                    .opacity(i == steps.count - 1 ? 0 : 1)
            }.frame(width: railW)
        }
    }

    private func lineStyle(solid: Bool) -> StrokeStyle {
        StrokeStyle(lineWidth: 3, lineCap: .round, dash: solid ? [] : [0.1, 8])
    }

    private func toggle(_ s: RoadmapStep) {
        Haptic.done()
        withAnimation(.snappy) { s.done.toggle(); s.doneAt = s.done ? Date() : nil }
        try? context.save()
    }

    /// Step cards match the habit tiles: a quiet dark card, white text, and one soft pastel colour per step
    /// for the accents (the resources pill, "up next", the border of the current card).
    private func card(_ s: RoadmapStep, index i: Int, current: Bool, skipped: Bool = false) -> some View {
        let tone = Theme.pastel(i)
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                if current { Text("UP NEXT").font(Theme.font(10, .bold)).tracking(1.4).foregroundStyle(tone) }
                else if skipped { Text("SKIPPED · TAP TO MARK LEARNED").font(Theme.font(10, .bold)).tracking(1.2).foregroundStyle(Theme.sub) }
                Text(s.title).font(Theme.font(15, current ? .bold : .semibold))
                    .foregroundStyle(s.done ? Theme.sub : Theme.ink)
                    .strikethrough(s.done, color: Theme.sub).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { toggle(s) }
            .accessibilityAddTraits(.isButton)
            resourceChip(s, tone: tone)
        }
        .padding(.horizontal, 20).padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(current ? 0.7 : 0), lineWidth: 0.8))
        .opacity(s.done ? 0.7 : 1)
    }

    private func resourceChip(_ s: RoadmapStep, tone: Color) -> some View {
        let has = !s.resources.isEmpty
        return Button { Haptic.tap(); resourceStep = s } label: {
            HStack(spacing: 5) {
                if !has {
                    Image(systemName: "plus").font(.system(size: 10, weight: .bold))
                    Text("Resources").font(Theme.font(12, .semibold))
                } else {
                    ForEach(s.resources.prefix(3)) { r in Image(systemName: r.symbol).font(.system(size: 11, weight: .semibold)) }
                    Text("\(s.resources.count)").font(Theme.font(12, .bold))
                    Image(systemName: "chevron.up").font(.system(size: 8, weight: .bold)).opacity(0.7)
                }
            }
            .foregroundStyle(tone)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(tone.opacity(has ? 0.14 : 0.06), in: Capsule())
            .overlay(Capsule().strokeBorder(tone.opacity(0.35), lineWidth: 0.7))
        }.buttonStyle(.plain).accessibilityLabel(has ? "\(s.resources.count) resources" : "Add resources")
    }

    /// Minimal stops: learned = solid white with a red tick, up next = a pulsing ring, skipped = a dashed ring, ahead = a faint ring.
    private func stop(number: Int, step: RoadmapStep, current: Bool, skipped: Bool, isLast: Bool) -> some View {
        Button { toggle(step) } label: {
            ZStack {
                if current { Circle().stroke(.white.opacity(0.5), lineWidth: 2).frame(width: 52, height: 52).scaleEffect(pulse ? 1.12 : 0.96).opacity(pulse ? 0.2 : 0.8) }
                if step.done {
                    Circle().fill(Color.white).frame(width: 40, height: 40)
                    Image(systemName: isLast ? "flag.fill" : "checkmark").font(.system(size: 16, weight: .heavy)).foregroundStyle(Theme.red)
                } else if skipped {
                    Circle().fill(Theme.red).frame(width: 40, height: 40)
                    Circle().strokeBorder(.white.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [3, 4])).frame(width: 40, height: 40)
                    Image(systemName: "forward.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(.white.opacity(0.7))
                } else {
                    Circle().fill(Theme.red).frame(width: 40, height: 40)
                    Circle().strokeBorder(.white.opacity(current ? 1 : 0.45), lineWidth: current ? 2.5 : 1.5).frame(width: 40, height: 40)
                    if isLast { Image(systemName: "flag").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(current ? 1 : 0.7)) }
                    else { Text("\(number)").font(Theme.font(16, current ? .heavy : .semibold)).foregroundStyle(.white.opacity(current ? 1 : 0.7)) }
                }
            }.frame(width: 56, height: 56)
        }
        .buttonStyle(.plain).accessibilityLabel("Step \(number): \(step.title)").accessibilityValue(step.done ? "learned" : (skipped ? "skipped" : "not yet"))
    }
}

private struct VLine: Shape {
    func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY)); return p }
}

/// The bottom sheet of links and files for one step.
struct StepResourcesSheet: View {
    @Bindable var step: RoadmapStep
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var adding = false
    @State private var newTitle = ""
    @State private var newURL = ""
    @State private var importing = false
    @State private var preview: URL?
    @State private var toRemove: StepResource?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(step.title).font(Theme.font(20, .heavy)).foregroundStyle(Theme.ink)
                        if step.resources.isEmpty && !adding {
                            VStack(spacing: 8) {
                                Image(systemName: "paperclip").font(.system(size: 28, weight: .bold)).foregroundStyle(Theme.sub)
                                Text("No resources yet.\nAdd a link or a PDF to keep it with this step.").font(Theme.font(15, .semibold))
                                    .foregroundStyle(Theme.sub).multilineTextAlignment(.center)
                            }.frame(maxWidth: .infinity).padding(.vertical, 26)
                        }
                        ForEach(step.resources) { r in resourceRow(r) }
                        if adding { addForm }
                        HStack(spacing: 10) {
                            addButton("Add link", "link") { withAnimation(.snappy) { adding.toggle() } }
                            addButton("Add PDF or file", "doc.badge.plus") { importing = true }
                        }.padding(.top, 4)
                    }.padding(20)
                }
            }
            .navigationTitle("Resources").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.foregroundStyle(Theme.coral).bold() } }
        }
        .presentationDetents([.medium, .large]).presentationDragIndicator(.visible).presentationBackground(Theme.bg)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item]) { result in importFile(result) }
        .quickLookPreview($preview)
        .confirmationDialog("Remove this resource?", isPresented: Binding(get: { toRemove != nil }, set: { if !$0 { toRemove = nil } }), titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let r = toRemove {
                    if let u = r.fileURL { try? FileManager.default.removeItem(at: u) }
                    step.resources.removeAll { $0.id == r.id }; try? context.save()
                }
                toRemove = nil
            }
            Button("Keep it", role: .cancel) { toRemove = nil }
        }
    }

    private func resourceRow(_ r: StepResource) -> some View {
        HStack(spacing: 6) {
            Button { open(r) } label: {
                HStack(spacing: 14) {
                    Image(systemName: r.symbol).font(.system(size: 19, weight: .bold)).foregroundStyle(Theme.onAccent)
                        .frame(width: 46, height: 46).background(Color.white, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.title.isEmpty ? r.host : r.title).font(Theme.font(16, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                        Text(r.host).font(Theme.font(13, .semibold)).foregroundStyle(Theme.sub).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: r.kind == .link ? "arrow.up.right" : "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.sub)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button { toRemove = r } label: {
                Image(systemName: "trash").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.sub).frame(width: 34, height: 40)
            }.buttonStyle(.plain).accessibilityLabel("Remove resource")
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var addForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Name (optional)", text: $newTitle).font(Theme.font(16, .semibold)).foregroundStyle(Theme.ink).tint(.white)
                .padding(12).background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            TextField("Paste the link", text: $newURL).font(Theme.font(16, .semibold)).foregroundStyle(Theme.ink).tint(.white)
                .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                .padding(12).background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            HStack {
                Button { Haptic.tap(); if let s = UIPasteboard.general.string { newURL = s } } label: {
                    Label("Paste", systemImage: "doc.on.clipboard").font(Theme.font(14, .bold)).foregroundStyle(Theme.coral)
                }.buttonStyle(.plain)
                Spacer()
                Button { saveLink() } label: {
                    Text("Save link").font(Theme.font(15, .heavy)).foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 18).padding(.vertical, 9).background(Theme.coral, in: Capsule())
                }.buttonStyle(.plain).disabled(newURL.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(14).background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func addButton(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); action() } label: {
            Label(title, systemImage: symbol).font(Theme.font(14, .bold)).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity).frame(height: 46)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [3, 5])))
        }.buttonStyle(.plain)
    }

    private func open(_ r: StepResource) {
        Haptic.tap()
        if r.kind == .link { if let u = URL(string: r.value) { openURL(u) } } else { preview = r.fileURL }
    }

    private func saveLink() {
        var s = newURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.lowercased().hasPrefix("http") { s = "https://" + s }
        guard let u = URL(string: s), u.host != nil else { return }
        var r = StepResource(); r.kind = .link; r.value = u.absoluteString
        r.title = newTitle.trimmingCharacters(in: .whitespaces)
        if r.title.isEmpty { r.title = r.host }
        Haptic.done()
        step.resources.append(r); try? context.save()
        newTitle = ""; newURL = ""; withAnimation(.snappy) { adding = false }
    }

    private func importFile(_ result: Result<URL, Error>) {
        guard case .success(let src) = result else { return }
        let scoped = src.startAccessingSecurityScopedResource()
        defer { if scoped { src.stopAccessingSecurityScopedResource() } }
        let name = "\(UUID().uuidString.prefix(8))-\(src.lastPathComponent)"
        let dest = StepResource.folder.appendingPathComponent(name)
        guard (try? FileManager.default.copyItem(at: src, to: dest)) != nil else { return }
        var r = StepResource(); r.kind = .file; r.value = name
        r.title = src.deletingPathExtension().lastPathComponent
        Haptic.done()
        step.resources.append(r); try? context.save()
    }
}

/// Paste a roadmap, name it, and it becomes its own tracked path.
struct RoadmapCreateSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var text = ""
    @State private var tag = ""
    @State private var tagTouched = false
    @State private var icon: String?
    @State private var start = Date()
    @State private var hasEnd = false
    @State private var end = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
    @Query private var existing: [Roadmap]

    private var shownIcon: String { icon ?? RoadmapIcons.suggest(for: title + " " + tag) }
    private var steps: [ParsedStep] { RoadmapPlanner.parseDetailed(text) }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("What are you learning?").font(Theme.font(15, .bold)).foregroundStyle(Theme.sub)
                        TextField("e.g. Painting", text: $title).font(Theme.font(20, .bold)).foregroundStyle(Theme.ink).tint(.white)
                            .padding(14).background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        Text("Tag and icon").font(Theme.font(15, .bold)).foregroundStyle(Theme.sub)
                        HStack(spacing: 10) {
                            Image(systemName: "number").font(.system(size: 14, weight: .heavy)).foregroundStyle(Theme.sub)
                            TextField("e.g. Painting", text: Binding(get: { tag }, set: { tag = $0; tagTouched = true })).font(Theme.font(17, .bold)).foregroundStyle(Theme.ink).tint(.white)
                        }.padding(14).background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        RoadmapIconPicker(selection: Binding(get: { shownIcon }, set: { icon = $0 }))

                        Text("Dates").font(Theme.font(15, .bold)).foregroundStyle(Theme.sub)
                        VStack(spacing: 0) {
                            HStack { Text("Start").font(Theme.font(16, .semibold)).foregroundStyle(Theme.ink); Spacer()
                                DatePicker("", selection: $start, displayedComponents: .date).labelsHidden().tint(.white) }
                                .padding(.horizontal, 16).padding(.vertical, 10)
                            Divider().overlay(.white.opacity(0.12)).padding(.leading, 16)
                            HStack { Text("End date").font(Theme.font(16, .semibold)).foregroundStyle(Theme.ink); Spacer()
                                if hasEnd { DatePicker("", selection: $end, in: start..., displayedComponents: .date).labelsHidden().tint(.white) }
                                Toggle("", isOn: $hasEnd.animation(.snappy)).labelsHidden().tint(Theme.deep) }
                                .padding(.horizontal, 16).padding(.vertical, 10)
                        }
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        if hasEnd { Text("You'll see how many days are left, and a warning when the end is near.").font(Theme.font(13, .medium)).foregroundStyle(Theme.sub) }

                        Text("Paste the whole roadmap, even straight from ChatGPT. Each numbered step is picked up with the links written under it.").font(Theme.font(15, .semibold)).foregroundStyle(Theme.sub)
                        ZStack(alignment: .topLeading) {
                            TextEditor(text: $text).scrollContentBackground(.hidden).font(Theme.font(15)).foregroundStyle(Theme.ink)
                                .frame(minHeight: 150).padding(10)
                            if text.isEmpty {
                                Text("1. Learn basic brush strokes\n   Resource: https://youtube.com/…\n2. Practise colour mixing\n   [Colour guide](https://…)")
                                    .font(Theme.font(15)).foregroundStyle(Theme.sub.opacity(0.6)).padding(.horizontal, 15).padding(.vertical, 18).allowsHitTesting(false)
                            }
                        }.background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                        Button { Haptic.tap(); if let s = UIPasteboard.general.string { text = s; if title.isEmpty, let t = RoadmapPlanner.title(from: s) { title = t } } } label: {
                            Label("Paste from clipboard", systemImage: "doc.on.clipboard").font(Theme.font(15, .bold)).foregroundStyle(Theme.coral)
                        }.buttonStyle(.plain)

                        if !steps.isEmpty { preview }
                    }.padding(20)
                }
            }
            .navigationTitle("New roadmap").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.foregroundStyle(Theme.coral).bold() } }
        }
        .presentationBackground(Theme.bg)
        .onChange(of: title) { _, new in if !tagTouched { tag = new } }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("\(steps.count) stops").font(Theme.font(17, .bold)).foregroundStyle(Theme.ink)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(steps.prefix(5).enumerated()), id: \.offset) { i, s in
                    HStack(spacing: 12) {
                        VStack(spacing: 0) {
                            Circle().stroke(.white, lineWidth: 2.5).frame(width: 26, height: 26)
                                .overlay(Text("\(i + 1)").font(Theme.font(12, .heavy)).foregroundStyle(.white))
                            if i < min(steps.count, 5) - 1 || steps.count > 5 {
                                Line().stroke(.white.opacity(0.5), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 5]))
                                    .frame(width: 2, height: 18).rotationEffect(.degrees(90)).frame(width: 2, height: 18)
                            }
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(s.title).font(Theme.font(14, .semibold)).foregroundStyle(Theme.ink).lineLimit(2)
                            if !s.links.isEmpty { Label("\(s.links.count) link\(s.links.count == 1 ? "" : "s")", systemImage: "link").font(Theme.font(11, .semibold)).foregroundStyle(Theme.sub) }
                        }.padding(.bottom, 14)
                        Spacer(minLength: 0)
                    }
                }
                if steps.count > 5 { Text("+ \(steps.count - 5) more stops").font(Theme.font(13, .semibold)).foregroundStyle(Theme.sub).padding(.leading, 38) }
            }
            Button { create() } label: {
                Text("Create roadmap").font(Theme.font(17, .heavy)).foregroundStyle(Theme.onAccent)
                    .frame(maxWidth: .infinity).frame(height: 54).background(Theme.coral, in: Capsule())
            }.buttonStyle(.plain)
        }
    }

    private func create() {
        Haptic.done()
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = name.isEmpty ? (RoadmapPlanner.title(from: text) ?? "My roadmap") : name
        let t = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        let r = Roadmap(title: finalName, tag: t.isEmpty ? finalName : t, icon: icon ?? RoadmapIcons.suggest(for: finalName + " " + t),
                        startDate: start, endDate: hasEnd ? max(end, start) : nil, accent: existing.count)
        context.insert(r)
        for (i, parts) in steps.enumerated() {
            let st = RoadmapStep(title: parts.title, order: i); st.resources = parts.links
            context.insert(st); st.roadmap = r
        }
        try? context.save()
        dismiss()
    }
}


/// Progress as a white thread that comes out of a soft track. When a step is ticked the thread draws itself back a little
/// like a snake, then slides ahead past the mark, settles, and a small sparkle pops at its tip.
struct ThreadProgress: View {
    let done: Int
    let total: Int
    @State private var shown: Double = 0       // where the worm's head rests (0...1 of the width)
    @State private var spark = 0
    @State private var ready = false
    @State private var plan: Inch? = nil

    /// One crawl: the worm inches from `from` to `to` in `n` strides.
    private struct Inch { let start: Date; let from: Double; let to: Double; let n: Int }
    private let cycle = 0.85
    private var target: Double { total == 0 ? 0 : Double(done) / Double(total) }

    private func ease(_ x: Double) -> Double { let c = min(1, max(0, x)); return c * c * (3 - 2 * c) }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, mid = g.size.height / 2
            ZStack(alignment: .topLeading) {
                Capsule().fill(Color.white.opacity(0.16)).frame(height: 16).position(x: w / 2, y: mid)
                if total > 1 && total <= 60 {
                    ForEach(1..<total, id: \.self) { i in
                        Circle().fill(Color.white.opacity(0.28)).frame(width: 3, height: 3)
                            .position(x: w * CGFloat(i) / CGFloat(total), y: mid)
                    }
                }
                TimelineView(.animation) { tl in
                    Canvas { ctx, size in
                        let x0: CGFloat = 8
                        var head = max(x0, CGFloat(shown) * size.width)
                        var tail = max(x0, head - 30)
                        var lift: CGFloat = 0
                        if let pl = plan {
                            let el = tl.date.timeIntervalSince(pl.start)
                            let total = Double(pl.n) * cycle
                            let a = CGFloat(pl.from) * size.width, z = CGFloat(pl.to) * size.width
                            let stride = (z - a) / CGFloat(pl.n)
                            let body = stride + 10                                   // length of the worm
                            if el >= 0 && el < total {
                                let c = min(pl.n - 1, Int(el / cycle)), u = el / cycle - Double(c)
                                let h0 = max(x0, a) + stride * CGFloat(c)
                                if u < 0.5 {                                         // tail slides up to the head: the body arches into a U
                                    let k = CGFloat(ease(u / 0.5))
                                    head = h0; tail = (h0 - body) + (body - 10) * k
                                } else {                                             // head reaches forward and the body flattens
                                    let k = CGFloat(ease((u - 0.5) / 0.5))
                                    tail = h0 - 10; head = h0 + stride * k
                                }
                                let chord = max(1, head - tail)
                                lift = min(17, 0.55 * sqrt(max(0, body * body - chord * chord)))
                            } else if el >= total { head = z; tail = max(x0, z - 30) }
                        }
                        // the solid trail behind the worm
                        if tail > x0 {
                            var trail = Path(); trail.move(to: CGPoint(x: x0, y: mid)); trail.addLine(to: CGPoint(x: tail, y: mid))
                            ctx.stroke(trail, with: .color(.white), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                        }
                        guard head > x0 + 0.5 else { return }
                        var worm = Path()
                        let steps = 28
                        for i in 0...steps {
                            let s = CGFloat(i) / CGFloat(steps)
                            let pt = CGPoint(x: tail + (head - tail) * s, y: mid - lift * sin(.pi * s))
                            if i == 0 { worm.move(to: pt) } else { worm.addLine(to: pt) }
                        }
                        ctx.stroke(worm, with: .color(.white), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
                        ctx.fill(Path(ellipseIn: CGRect(x: head - 5.5, y: mid - 5.5, width: 11, height: 11)), with: .color(.white))
                        ctx.fill(Path(ellipseIn: CGRect(x: head - 1, y: mid - 2.5, width: 2.2, height: 2.2)), with: .color(Theme.red))
                    }
                }
                SparkleBurst(trigger: spark, tint: .white, scale: 1.9, ring: true).position(x: max(8, shown * w), y: mid)
            }
        }
        .frame(height: 40)
        .onAppear { shown = target; ready = true }
        .onChange(of: done) { old, new in move(from: old, to: new) }
        .accessibilityElement().accessibilityLabel("\(done) of \(total) steps learned")
    }

    private func move(from old: Int, to new: Int) {
        guard ready, total > 0 else { shown = target; return }
        let from = Double(old) / Double(total), to = Double(new) / Double(total)
        if to <= from { plan = nil; withAnimation(.easeInOut(duration: 0.4)) { shown = to }; return }
        // an inchworm: arch up into a U, reach forward, repeat until it gets there
        let n = max(1, min(6, Int(((to - from) * 320 / 30).rounded(.up))))
        plan = Inch(start: Date(), from: from, to: to, n: n)
        let t = Double(n) * cycle
        DispatchQueue.main.asyncAfter(deadline: .now() + t) { shown = to; plan = nil; spark += 1 }
    }
}

/// Shown when the last step is ticked: confetti and a congratulation card.
struct RoadmapCelebration: View {
    let roadmap: Roadmap
    var onClose: () -> Void
    @State private var pop = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea().onTapGesture { onClose() }
            ConfettiBurst().ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 14) {
                Image(systemName: "trophy.fill").font(.system(size: 40, weight: .bold)).foregroundStyle(Theme.onAccent)
                    .frame(width: 92, height: 92).background(Color.white, in: Circle())
                    .scaleEffect(pop ? 1 : 0.4).rotationEffect(.degrees(pop ? 0 : -20))
                Text("You did it, Yash!").font(Theme.font(26, .heavy)).foregroundStyle(Theme.ink)
                Text("All \(roadmap.steps.count) steps of \(roadmap.title) learned.").font(Theme.font(16, .semibold))
                    .foregroundStyle(Theme.sub).multilineTextAlignment(.center)
                Button { Haptic.tap(); onClose() } label: {
                    Text("Nice").font(Theme.font(17, .heavy)).foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity).frame(height: 50).background(Color.white, in: Capsule())
                }.buttonStyle(.plain).padding(.top, 6)
            }
            .padding(24).frame(maxWidth: 320)
            .background(Theme.red, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: 1))
            .scaleEffect(pop ? 1 : 0.85).opacity(pop ? 1 : 0)
        }
        .onAppear { withAnimation(.spring(response: 0.55, dampingFraction: 0.6)) { pop = true } }
    }
}

private struct ConfettiBurst: View {
    struct Piece { var x, delay, speed, sway, phase, spin, size: Double; var color: Color; var round: Bool }
    @State private var start = Date()
    private let pieces: [Piece] = {
        let colors = (0..<8).map { Theme.pastel($0) } + [.white]
        return (0..<110).map { _ in
            Piece(x: .random(in: 0...1), delay: .random(in: 0...1.4), speed: .random(in: 170...330), sway: .random(in: 1.5...4),
                  phase: .random(in: 0...6.3), spin: .random(in: -6...6), size: .random(in: 6...12), color: colors.randomElement()!, round: Bool.random())
        }
    }()

    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSince(start)
                for p in pieces where t > p.delay {
                    let y = (t - p.delay) * p.speed - 30
                    if y > size.height + 30 { continue }
                    let x = p.x * size.width + sin(t * p.sway + p.phase) * 22
                    var c = ctx
                    c.translateBy(x: x, y: y); c.rotate(by: .radians(t * p.spin + p.phase))
                    let r = CGRect(x: -p.size / 2, y: -p.size / 3, width: p.size, height: p.size * 0.66)
                    c.fill(p.round ? Path(ellipseIn: r) : Path(roundedRect: r, cornerRadius: 2), with: .color(p.color))
                }
            }
        }
    }
}


/// One short segment per step, kept inside the screen margins. Learned = solid, skipped (earlier than a step you finished) = hollow dashed, ahead = faint.
struct StepTrack: View {
    let done: [Bool]
    static func skipped(_ d: [Bool]) -> Int {
        guard let f = d.lastIndex(of: true) else { return 0 }
        return d[..<f].filter { !$0 }.count
    }
    var body: some View {
        let furthest = done.lastIndex(of: true) ?? -1
        let next = done.firstIndex(of: false)
        GeometryReader { g in
            if done.count <= 30 {
                HStack(spacing: 4) {
                    ForEach(Array(done.enumerated()), id: \.offset) { i, d in
                        let skipped = !d && i < furthest
                        ZStack {
                            Capsule().fill(d ? Color.white : Color.white.opacity(0.14))
                            if skipped { Capsule().strokeBorder(.white.opacity(0.65), style: StrokeStyle(lineWidth: 1.4, dash: [3, 3])) }
                            if i == next && !skipped { Capsule().strokeBorder(.white.opacity(0.9), lineWidth: 1.5) }
                        }.frame(height: 8)
                    }
                }.frame(width: g.size.width)
            } else {
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.14))
                    Capsule().fill(.white).frame(width: g.size.width * CGFloat(done.filter { $0 }.count) / CGFloat(max(1, done.count)))
                }.frame(height: 8)
            }
        }
        .frame(height: 8).animation(.snappy, value: done)
    }
}

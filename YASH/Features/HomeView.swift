import SwiftUI
import SwiftData

struct HomeView: View {
    @Query(sort: \Habit.createdAt) private var habits: [Habit]
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: HomeTab
    @State private var slotFilter: TimeSlot?          // nil = every time of day on one screen
    @State private var showEditor = false
    @State private var showRoadmap = false
    @State private var showAddChoice = false
    @State private var showColors = false
    @State private var showRitual = false
    @AppStorage("yash.ambience") private var ambience = "auto"
    @State private var showTaskAdd = false
    @State private var showSavedAdd = false
    @State private var goodMode = GoodMode.habits
    @State private var barCollapsed = false
    enum GoodMode { case habits, roadmaps, care }
    @AppStorage("yash.compactHabits") private var compact = true      // false = the original two-per-row tiles
    private let grid3 = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
    @Query(sort: \Roadmap.createdAt) private var roadmaps: [Roadmap]
    @Query private var dayTasks: [DayTask]
    @State private var showArrange = false
    @State private var showEndAlert = false
    @State private var endAlertText = ""
    @AppStorage("yash.endOfDay") private var endOfDayOn = true
    @AppStorage("yash.endOfDay.shown") private var endShownDay = ""
    #if DEBUG
    @State private var debugHabit: Habit?
    #endif
    @Query private var savedItems: [SavedItem]
    #if DEBUG
    @State private var debugRoadmap: Roadmap?
    #endif

    private let grid = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    init() {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        _tab = State(initialValue: a.contains("-debug-bad") ? .bad : (a.contains("-debug-tasks") ? .tasks : (a.contains("-debug-saved") ? .saved : .good)))
        #else
        _tab = State(initialValue: .good)
        #endif
    }

    private var bad: Bool { true }            // red & white everywhere
    private var onBad: Bool { tab == .bad }
    private var kind: HabitKind { onBad ? .bad : .good }
    private var skin: Skin { .of(kind) }
    private var ofKind: [Habit] { habits.filter { $0.kind == kind }.sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    feedback
                    if goodMode == .roadmaps {
                        RoadmapList(roadmaps: roadmaps) { showRoadmap = true }.padding(.top, 20)
                    } else if goodMode == .care {
                        CareTab().padding(.top, 12)
                    } else {
                        tabPicker
                        switch tab {
                        case .tasks: TasksTab()
                        case .saved: SavedTab()
                        case .bad: if ofKind.isEmpty { empty } else { habitSummary; LazyVGrid(columns: grid, spacing: 10) { ForEach(ofKind) { h in HabitCard(habit: h).reorderable(h, move: moveHabit) } } }
                        case .good:
                            if ofKind.isEmpty { empty } else { habitSummary; slotRow.padding(.top, 4); sections }
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.top, 0).padding(.bottom, 40)
            }
            .scrollBounceBehavior(.always)
            .simultaneousGesture(
                // finger moving up (scrolling down) shrinks the bar to the active icon; moving down opens it again
                DragGesture(minimumDistance: 12).onChanged { v in
                    let dy = v.translation.height
                    if dy < -14, !barCollapsed { withAnimation(.snappy) { barCollapsed = true } }
                    else if dy > 14, barCollapsed { withAnimation(.snappy) { barCollapsed = false } }
                }
            )
            .background { ZStack { (bad ? Theme.red : Theme.bg); WeatherAmbience() }.ignoresSafeArea() }
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .safeAreaInset(edge: .bottom, spacing: 0) { modeSwitch.padding(.bottom, 26).padding(.top, 8) }
            .navigationDestination(for: Habit.self) { HabitDetailView(habit: $0) }
            .navigationDestination(for: Roadmap.self) { RoadmapDetailView(roadmap: $0) }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showRitual) { RitualView(quick: true) { showRitual = false } }
            .sheet(isPresented: $showEditor) { HabitEditor(habit: nil, startKind: kind) }
            .sheet(isPresented: $showRoadmap) { RoadmapCreateSheet() }
            .sheet(isPresented: $showTaskAdd) { TaskCaptureSheet(defaultDay: Calendar.current.startOfDay(for: Date()), startTyping: true) }
            .sheet(isPresented: $showSavedAdd) { SavedAddSheet(startCategory: nil) }
            .overlay(alignment: .topTrailing) { addMenu }
            .overlay(alignment: .topLeading) { ColorMenuOverlay(showColors: $showColors) }
            .onChange(of: roadmaps.count) { old, new in if new > old { goodMode = .roadmaps } }
            #if DEBUG
            .fullScreenCover(item: $debugHabit) { h in NavigationStack { HabitDetailView(habit: h) } }
            .fullScreenCover(item: $debugRoadmap) { r in NavigationStack { RoadmapDetailView(roadmap: r) } }
            #endif
            .animation(.easeInOut(duration: 0.3), value: tab)
            .onAppear {
                WeatherModel.shared.refresh()
                #if DEBUG
                DebugSeed.run(context); if ProcessInfo.processInfo.arguments.contains("-debug-editor") { showEditor = true }
                if ProcessInfo.processInfo.arguments.contains("-debug-rmtab") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { goodMode = .roadmaps } }
                if ProcessInfo.processInfo.arguments.contains("-debug-colors") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { showColors = true } }
                if ProcessInfo.processInfo.arguments.contains("-debug-menu") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { showAddChoice = true } }
                if ProcessInfo.processInfo.arguments.contains("-debug-arrange") { DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { showArrange = true } }
                if ProcessInfo.processInfo.arguments.contains("-debug-care") { YASHApp.seedCare(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { goodMode = .care } }
                if ProcessInfo.processInfo.arguments.contains("-debug-habit") { DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { debugHabit = ((try? context.fetch(FetchDescriptor<Habit>())) ?? []).first } }
                if ProcessInfo.processInfo.arguments.contains("-debug-roadmap") { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { let r = (try? context.fetch(FetchDescriptor<Roadmap>())) ?? []; debugRoadmap = r.first } }
                #endif
                Reminders.refresh(context)
                SavedIngest.run(context)
                syncWidget()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { checkEndOfDay() }
            }
            .onChange(of: scenePhase) { _, p in
                if p == .active { Reminders.refresh(context); SavedIngest.run(context); checkEndOfDay() }
                syncWidget()
            }
            .onChange(of: widgetSignature) { _, _ in syncWidget() }
            .alert("Anything left to tick?", isPresented: $showEndAlert) {
                Button("OK", role: .cancel) {}
                Button("Turn off this check", role: .destructive) { endOfDayOn = false; Reminders.refresh(context) }
            } message: { Text(endAlertText) }
        }
    }

    // MARK: Pieces

    /// The top level: Habits | Roadmaps, centred. Habits holds Good / Tasks / Bad / Saved; Roadmaps is its own world below.
    @Namespace private var modeNS
    private var modeSwitch: some View {
        let all: [(GoodMode, String, String)] = [(.habits, "Habits", "heart.fill"), (.roadmaps, "Roadmaps", "point.topleft.down.to.point.bottomright.curvepath.fill"), (.care, "Care", "leaf.fill")]
        let items = barCollapsed ? all.filter { $0.0 == goodMode } : all
        return HStack(spacing: 0) {
            if !barCollapsed { Spacer(minLength: 0) }
            HStack(spacing: 4) {
                ForEach(items, id: \.1) { m, label, icon in
                    let on = goodMode == m
                    Button {
                        Haptic.tap()
                        if barCollapsed { withAnimation(.snappy) { barCollapsed = false } } else { withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) { goodMode = m } }
                    } label: {
                        // icon and name side by side
                        HStack(spacing: 8) {
                            Image(systemName: (m == .habits && !on) ? "heart" : icon).font(.system(size: barCollapsed ? 24 : 19, weight: .medium))
                            if !barCollapsed { Text(label).font(Theme.font(15, .medium)).lineLimit(1).fixedSize() }
                        }
                        .foregroundStyle(on ? Theme.red : .white.opacity(0.85))
                        .padding(.horizontal, barCollapsed ? 0 : 15)
                        .frame(width: barCollapsed ? 48 : nil, height: 48)
                        .background {
                            if on { Capsule().fill(Color.white).matchedGeometryEffect(id: "modePill", in: modeNS) }
                        }
                    }.buttonStyle(.plain).accessibilityLabel(label).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(4)
            // same light translucent tint as the Good/Tasks/Bad/Saved bar, over a frosted (light) blur: glass
            .background { Capsule().fill(.ultraThinMaterial).environment(\.colorScheme, .light).opacity(0.45) }
            .background(Color.white.opacity(0.18), in: Capsule())
            .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.15)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.6))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
    }

    /// Compact / detailed habit tiles, on the Good tab.
    private var tileToggle: some View {
        HStack {
            Spacer()
            Button { Haptic.tap(); withAnimation(.snappy) { compact.toggle() } } label: {
                Image(systemName: compact ? "rectangle.grid.1x2" : "square.grid.3x3").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.coral)
                    .frame(width: 34, height: 34).background(Theme.coral.opacity(0.14), in: Circle())
            }.buttonStyle(.plain).accessibilityLabel(compact ? "Switch to detailed tiles" : "Switch to compact tiles")
        }
    }

    /// White dropdown right under the + button: a habit or a learning roadmap.
    @ViewBuilder private var addMenu: some View {
        if showAddChoice {
            ZStack(alignment: .topTrailing) {
                Color.clear.contentShape(Rectangle()).ignoresSafeArea().onTapGesture { withAnimation(.snappy) { showAddChoice = false } }
                VStack(spacing: 0) {
                    ForEach([("Habit", "checkmark.circle"), ("Roadmap", "point.topleft.down.to.point.bottomright.curvepath")], id: \.0) { label, icon in
                        Button {
                            Haptic.tap(); withAnimation(.snappy) { showAddChoice = false }
                            if label == "Habit" { showEditor = true } else { showRoadmap = true }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: icon).font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.75)).frame(width: 20)
                                Text(label).font(Theme.font(17, .medium)).foregroundStyle(.white)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 18).frame(height: 54).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(MenuRowStyle())
                        if label == "Habit" { Rectangle().fill(.white.opacity(0.14)).frame(height: 0.5) }
                    }
                }
                .frame(width: 184)
                .background(Theme.deep.opacity(0.88), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 0.8))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
                .padding(.trailing, 16).padding(.top, 58)
                .transition(.scale(scale: 0.85, anchor: .topTrailing).combined(with: .opacity))
            }
        }
    }

    /// The + at the top always sits in the same place; what it does depends on the tab you are in.
    private func addTapped() {
        if goodMode == .roadmaps { showRoadmap = true; return }
        if goodMode == .care { return }
        switch tab {
        case .good: withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { showAddChoice.toggle() }
        case .tasks: showTaskAdd = true
        case .bad: showEditor = true
        case .saved: showSavedAdd = true
        }
    }

    private var addLabel: String {
        if goodMode == .roadmaps { return "New roadmap" }
        if goodMode == .care { return "" }
        switch tab {
        case .good: return "New habit or roadmap"
        case .tasks: return "New task"
        case .bad: return "New habit to avoid"
        case .saved: return "Save a link"
        }
    }

    private var header: some View {
        ZStack {
            if goodMode == .roadmaps || goodMode == .care {
                Text(goodMode == .care ? "Care" : "Roadmaps").font(Theme.font(22, .heavy)).foregroundStyle(skin.ink)
            } else {
            VStack(spacing: 1) {
                Text("TODAY").font(Theme.font(11, .heavy)).tracking(1.6).foregroundStyle(bad ? .white.opacity(0.7) : Theme.coral)
                Text(Date().formatted(.dateTime.weekday(.abbreviated).day().month(.wide))).font(Theme.font(17)).foregroundStyle(skin.ink)
            }
            }
            HStack {
                // Tap: next colour. Press and hold: pick any colour from the list.
                YashLogo().foregroundStyle(skin.ink).frame(width: 64, height: 34, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { Haptic.tap(); withAnimation(.easeInOut(duration: 0.3)) { Palettes.cycle() } }
                    .onLongPressGesture(minimumDuration: 0.4) { Haptic.press(); withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { showColors = true } }
                    .accessibilityLabel("Yash. Tap for the next colour, press and hold to choose one").accessibilityAddTraits(.isButton)
                Spacer()
                Button { Haptic.tap(); showRitual = true } label: {
                    Image(systemName: "sun.max").font(.system(size: 20, weight: .medium)).foregroundStyle(.white)
                        .frame(width: 44, height: 44).background(.white.opacity(0.18), in: Circle())
                }.accessibilityLabel("Morning ritual")
                Button { Haptic.tap(); addTapped() } label: {
                    Image(systemName: "plus").font(.system(size: 18, weight: .heavy)).foregroundStyle(bad ? Theme.red : .white)
                        .rotationEffect(.degrees(showAddChoice && tab == .good ? 45 : 0))
                        .animation(.spring(response: 0.35, dampingFraction: 0.65), value: showAddChoice)
                        .frame(width: 44, height: 44).background(bad ? Color.white : Theme.coral, in: Circle())
                }.accessibilityLabel(addLabel).opacity(goodMode == .care ? 0 : 1).disabled(goodMode == .care)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 6)
        .background(bad ? Theme.red : Theme.bg)
    }

    /// "Yash, you did a fab job yesterday": one line you can take in at a glance.
    /// Makes "4 of 6" bold, in the same font.
    private static func boldCount(_ t: String) -> Text {
        guard let r = t.range(of: #"\d+ of \d+"#, options: .regularExpression) else { return Text(t) }
        return Text(String(t[..<r.lowerBound])) + Text(String(t[r])).fontWeight(.heavy) + Text(String(t[r.upperBound...]))
    }

    /// Just the first sentence, so the streak line stays on one row.
    private static func firstSentence(_ t: String) -> String {
        guard let r = t.range(of: ". ") else { return t }
        return String(t[..<r.lowerBound]) + "."
    }

    /// The line under "Day streak" follows the tab you are on: habits, today's tasks, bad habits, or saved links.
    /// Changes whenever something the widget shows changes (habit ticks, tasks added, ticked or removed).
    private var widgetSignature: [Int] {
        [habits.count, habits.reduce(0) { $0 + ($1.logs?.count ?? 0) }, dayTasks.count, dayTasks.filter(\.done).count]
    }

    /// After 9:30 pm, once a day: say which habits are still unticked.
    private func checkEndOfDay() {
        guard endOfDayOn, !habits.isEmpty else { return }
        let now = Date(), cal = Calendar.current
        guard let t = cal.date(bySettingHour: Reminders.endOfDayTime.hour, minute: Reminders.endOfDayTime.minute, second: 0, of: now), now >= t else { return }
        let key = now.formatted(.iso8601.year().month().day())
        guard endShownDay != key else { return }
        let today = HabitLogic.startOfDay(now)
        let open = Reminders.forgotten(habits.sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
            .map { ($0.name, HabitLogic.isPlanned($0.plan, on: today), $0.isDone(today)) })
        guard !open.isEmpty else { return }
        endShownDay = key; endAlertText = Reminders.forgottenText(open); showEndAlert = true
    }

    private func syncWidget() { WidgetSync.refresh(habits: habits, tasks: dayTasks, opened: scenePhase == .active) }

    private func streakLine(_ m: (text: String, symbol: String)?) -> (text: String, symbol: String)? {
        switch tab {
        case .tasks:
            let cal = Calendar.current
            let list = dayTasks.filter { cal.isDateInToday($0.day) }
            let done = list.filter(\.done).count
            if list.isEmpty { return ("Nothing planned today. Tap the mic and say it.", "checklist") }
            if done == list.count { return ("All done today, \(done) of \(list.count) tasks. Nice work, Yash.", "checkmark.circle.fill") }
            return ("\(done) of \(list.count) tasks done today, \(list.count - done) to go.", "checklist")
        case .saved:
            let n = savedItems.count, done = savedItems.filter(\.done).count
            if n == 0 { return ("Nothing saved yet. Share a link to start.", "bookmark.fill") }
            if done == n { return ("You've got through all \(n) saved links.", "bookmark.fill") }
            return ("\(done) of \(n) saved links watched or read.", "bookmark.fill")
        case .bad:
            if m == nil { return (ofKind.isEmpty ? "Add a habit you want to quit." : "Hold every one of them today, Yash.", "shield.fill") }
            return m
        case .good:
            return m
        }
    }

    @ViewBuilder private var feedback: some View {
        // the streak is the same on every tab: days in a row with at least one good habit done
        let good = habits.filter { $0.kind == .good }
        let msgSet = onBad ? ofKind : good
        let r = Yesterday.result(msgSet.map { ($0.plan, $0.doneDays, $0.createdAt) })
        let doy = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        let m = streakLine(Yesterday.message(r, dayOfYear: doy, bad: onBad))
        let streak = HabitLogic.overallStreak(doneSets: good.map { $0.doneDays })
        if goodMode == .roadmaps || goodMode == .care {
            EmptyView()
        } else if streak > 0 {
            // plain and left-aligned: flame, big number, and beside it "day streak" over one short line
            HStack(alignment: .center, spacing: 4) {
                Image(systemName: "flame.fill").font(.system(size: 34, weight: .bold))
                    .foregroundStyle(LinearGradient(colors: [Color(hex: 0xFFD84D), Color(hex: 0xFF8A1F)], startPoint: .top, endPoint: .bottom))
                Text("\(streak)").font(Theme.font(60, .heavy)).foregroundStyle(.white).contentTransition(.numericText())
                VStack(alignment: .leading, spacing: 3) {
                    Text("Day streak").font(Theme.font(18, .bold)).foregroundStyle(.white.opacity(0.9))
                    if let m { Self.boldCount(Self.firstSentence(m.text)).font(Theme.font(13, .medium)).foregroundStyle(.white.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.6) }
                }.padding(.leading, 10)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4).padding(.top, 2)
            .accessibilityElement(children: .combine).accessibilityLabel("\(streak) day streak across all habits")
        } else if let m {
            HStack(spacing: 12) {
                Image(systemName: m.symbol).font(.system(size: 18, weight: .bold)).foregroundStyle(bad ? .white : Theme.coral)
                Text(m.text).font(Theme.font(15, .semibold)).foregroundStyle(skin.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14).background(skin.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private var tabPicker: some View {
        HStack(spacing: 4) {
            ForEach(HomeTab.allCases) { t in
                let on = tab == t
                Button { Haptic.tap(); tab = t } label: {
                    VStack(spacing: 4) {
                        Image(systemName: t.symbol(selected: on)).font(.system(size: 16, weight: .semibold)).frame(height: 20)
                        Text(t.short).font(Theme.font(12, .semibold)).lineLimit(1)
                    }
                    .foregroundStyle(on ? (bad ? Theme.red : Theme.coral) : (bad ? .white.opacity(0.8) : Theme.sub))
                    .frame(maxWidth: .infinity).frame(height: 54)
                    .background(on ? Color.white : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(on && !bad ? 0.06 : 0), radius: 4, y: 1)
                }.buttonStyle(.plain).accessibilityLabel(t.label)
            }
        }
        .padding(5).background(bad ? Color.white.opacity(0.18) : Color.black.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// Morning / Afternoon / Evening / Night. Tap one to show only that time of day; tap again to see everything.
    @State private var animSlot: TimeSlot?
    @State private var animOn = false

    private func playSlot(_ s: TimeSlot) {
        animSlot = s; animOn = false
        withAnimation(.spring(response: 0.45, dampingFraction: 0.4)) { animOn = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { withAnimation(.easeOut(duration: 0.25)) { animOn = false } }
    }

    private func slotEffect(_ s: TimeSlot) -> (scale: CGFloat, rot: Double, dy: CGFloat) {
        guard animOn, animSlot == s else { return (1, 0, 0) }
        switch s {
        case .morning: return (1.18, 0, -6)       // the sun rises
        case .afternoon: return (1.15, 90, 0)     // the sun turns
        case .evening: return (1.18, 0, 5)        // the sun settles
        case .night: return (1.15, -22, 0)        // the moon tips
        }
    }

    /// "2 of 9 done today", like the Tasks tab, with a button to put your habits in order.
    private var habitSummary: some View {
        let today = HabitLogic.startOfDay(Date())
        let due = ofKind.filter { HabitLogic.isPlanned($0.plan, on: today) }
        let done = due.filter { $0.isDone(today) }.count
        let word = onBad ? "resisted" : "done"
        return HStack(spacing: 12) {
            ZStack {
                ActivityRing(progress: due.isEmpty ? 0 : Double(done) / Double(due.count), lineWidth: 6)
                Text("\(done)/\(due.count)").font(Theme.font(12, .bold)).foregroundStyle(Theme.ink)
            }
            .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 1) {
                Text(due.isEmpty ? "Nothing due today" : done == due.count ? "All \(due.count) \(word) today" : "\(done) of \(due.count) \(word) today")
                    .font(Theme.font(17, .bold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.8)
                if !due.isEmpty && done < due.count {
                    Text("\(due.count - done) to go · hold a habit and drag to reorder").font(Theme.font(13, .medium)).foregroundStyle(Theme.sub)
                }
            }
            Spacer(minLength: 0)
            Button { Haptic.tap(); showArrange = true } label: {
                Image(systemName: "arrow.up.arrow.down").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.ink)
                    .frame(width: 36, height: 36).background(Color.white.opacity(0.16), in: Circle())
            }.buttonStyle(.plain).accessibilityLabel("Arrange habits")
        }
        .padding(.top, 8)
        .sheet(isPresented: $showArrange) { ArrangeHabitsSheet(kind: kind) }
    }

    private var slotRow: some View {
        HStack(spacing: 8) {
            ForEach(TimeSlot.allCases) { s in
                let on = slotFilter == s
                let count = ofKind.filter { $0.slot == s }.count
                Button { Haptic.tap(); withAnimation(.snappy) { slotFilter = on ? nil : s }; playSlot(s) } label: {
                    VStack(spacing: 5) {
                        let fx = slotEffect(s)
                        Image(systemName: s.symbol).font(.system(size: 24, weight: .regular)).frame(height: 28)
                            .scaleEffect(fx.scale).rotationEffect(.degrees(fx.rot)).offset(y: fx.dy)
                        Text(s.label).font(Theme.font(12, on ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.8)
                        Circle().fill(on ? Theme.coral : .clear).frame(width: 5, height: 5)
                    }
                    .foregroundStyle(on ? Theme.coral : (count == 0 ? Theme.sub.opacity(0.4) : Theme.sub))
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel(s.label).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    /// Every habit shows at every time of day (you can do them whenever). Picking a time puts the habits that usually
    /// belong there first; the rest follow under "Any time".
    private var sections: some View {
        let now = TimeSlot.current()
        let all = TimeSlot.ordered(from: now).flatMap { s in ofKind.filter { $0.slot == s } }
        let primary = slotFilter == nil ? all : all.filter { $0.slot == slotFilter }
        let others = slotFilter == nil ? [] : all.filter { $0.slot != slotFilter }
        return VStack(spacing: 14) {
            habitGrid(primary)
            if !others.isEmpty {
                HStack { Text("ANY TIME").font(Theme.font(12, .heavy)).tracking(1.4).foregroundStyle(Theme.sub); Spacer() }.padding(.top, 4)
                habitGrid(others)
            }
        }
    }

    @ViewBuilder private func habitGrid(_ list: [Habit]) -> some View {
        if compact {
            LazyVGrid(columns: grid3, spacing: 8) { ForEach(list) { h in CompactHabitCard(habit: h, tone: tone(of: h)).reorderable(h, move: moveHabit) } }
        } else {
            LazyVGrid(columns: grid, spacing: 10) { ForEach(list) { h in HabitCard(habit: h, showSlot: true, tone: tone(of: h)).reorderable(h, move: moveHabit) } }
        }
    }

    /// Dropping one habit on another puts it in that spot. Only inside the same time of day (the Bad tab is one list).
    private func moveHabit(_ dragged: String, onto target: Habit) {
        let all = ofKind
        guard let d = all.first(where: { $0.id.uuidString == dragged }), d.id != target.id else { return }
        func same(_ h: Habit) -> Bool { onBad || h.slot == target.slot }
        guard same(d) else { Haptic.press(); return }
        var group = all.filter(same)
        guard let i = group.firstIndex(where: { $0.id == d.id }), let j = group.firstIndex(where: { $0.id == target.id }) else { return }
        group.remove(at: i); group.insert(d, at: j)
        var q = group.makeIterator()
        let merged = all.map { same($0) ? q.next()! : $0 }
        withAnimation(.snappy) { for (n, h) in merged.enumerated() { h.sortOrder = n } }
        try? context.save(); Haptic.tap()
    }

    /// Each habit's colour follows its place in your list, so neighbours never look alike.
    private func tone(of h: Habit) -> Int { habits.firstIndex { $0.id == h.id } ?? 0 }

    private var empty: some View {
        VStack(spacing: 14) {
            Text(onBad ? "No bad habits tracked." : "No habits yet.").font(Theme.font(18)).foregroundStyle(skin.ink)
            Text(onBad ? "Add one you want to quit. Fill today's square for every day you resist it." : "Add a habit or a weekly routine, and its squares show up here.")
                .font(Theme.font(15, .medium)).foregroundStyle(skin.sub).multilineTextAlignment(.center)
            Button { showEditor = true } label: {
                Text("Create habit").font(Theme.font(17)).foregroundStyle(bad ? Theme.red : .white).frame(maxWidth: .infinity).frame(height: 52)
                    .background(bad ? Color.white : Theme.coral, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }.buttonStyle(.plain)
        }
        .padding(.vertical, 36).padding(.horizontal, 12)
    }
}

/// A soft tint under the finger on the add menu rows.
private struct MenuRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(Color.white.opacity(configuration.isPressed ? 0.14 : 0))
    }
}

#if DEBUG
/// Sample data for simulator screenshots only (launch with -debug-seed).
enum DebugSeed {
    static func run(_ ctx: ModelContext) {
        guard ProcessInfo.processInfo.arguments.contains("-debug-seed"),
              ((try? ctx.fetch(FetchDescriptor<Habit>())) ?? []).isEmpty else { return }
        let r = Roadmap(title: "Painting", endDate: Calendar.current.date(byAdding: .day, value: 5, to: Date()), accent: 1)
        ctx.insert(r)
        for (i, t) in ["Learn basic brush strokes", "Practise colour mixing", "Sketch simple shapes", "Paint a still life", "Learn light and shadow", "Paint a simple landscape", "Try portraits"].enumerated() {
            let st = RoadmapStep(title: t, order: i); st.done = i < 2
            if i == 2 { var a = StepResource(); a.value = "https://www.youtube.com/watch?v=abc"; a.title = "Shapes for beginners"; var b = StepResource(); b.kind = .file; b.value = "sketching-guide.pdf"; b.title = "Sketching guide"; st.resources = [a, b] }
            if i == 3 { var a = StepResource(); a.value = "https://www.artistsnetwork.com/still-life"; a.title = "Still life basics"; st.resources = [a] }
            ctx.insert(st); st.roadmap = r
        }
        let items: [(String, String, HabitKind, TimeSlot, Int, [Int: [String]])] = [
            ("Hair care routine", "💇", .good, .night, 1, [2: ["Wash hair"], 3: ["Scalp oil", "Massage 5 min"], 4: ["Scalp oil", "Massage 5 min"], 6: ["Hair mask"]]),
            ("Wake up early", "☀️", .good, .morning, 0, [:]),
            ("Drink water", "💧", .good, .afternoon, 4, [:]),
            ("Read 10 minutes", "📚", .good, .evening, 2, [:]),
            ("Stretch", "🤸", .good, .morning, 5, [:]),
            ("Meditate", "🧘", .good, .morning, 2, [:]),
            ("Scrolling in bed", "📵", .bad, .night, 3, [:]),
            ("Sugar", "🍬", .bad, .night, 3, [:]),
        ]
        let cal = Calendar.current
        for (i, it) in items.enumerated() {
            let h = Habit(name: it.0, emoji: it.1, kind: it.2, slot: it.3, colorIndex: it.4, plan: it.5)
            h.createdAt = cal.date(byAdding: .day, value: -40, to: Date())!
            ctx.insert(h)
            for d in 1..<cal.component(.day, from: Date()) + 1 where (d * 5 + i * 3) % 4 != 0 {
                let day = HabitLogic.startOfDay(cal.date(byAdding: .day, value: -d, to: Date())!)
                if HabitLogic.isPlanned(it.5, on: day) { let l = HabitLog(day: day); l.habit = h; ctx.insert(l) }
            }
        }
        let today = cal.startOfDay(for: Date())
        for (i, t) in ["Call the bank", "Buy milk", "Send the invoice", "Gym bag ready"].enumerated() { let k = DayTask(title: t, day: today, order: i); k.done = i == 0; ctx.insert(k) }
        ctx.insert(DayTask(title: "Book dentist", day: cal.date(byAdding: .day, value: 2, to: today)!, order: 0))
        try? ctx.save()
    }
}
#endif


private extension View {
    /// Press and hold, then drag onto another habit to take its place.
    func reorderable(_ h: Habit, move: @escaping (String, Habit) -> Void) -> some View {
        self.draggable(h.id.uuidString)
            .dropDestination(for: String.self) { items, _ in
                guard let id = items.first else { return false }
                move(id, h); return true
            }
    }
}

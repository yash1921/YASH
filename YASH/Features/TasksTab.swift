import SwiftUI
import SwiftData

/// The Tasks tab: what you need to do today, and the week as a Kanban of day columns.
struct TasksTab: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \DayTask.order) private var all: [DayTask]
    @State private var selected = Calendar.current.startOfDay(for: Date())   // the day being planned
    @State private var showWeek = false
    @State private var pickDate = false
    @State private var showHistory = false
    @State private var showBoard = false
    @State private var capture: CaptureRequest?
    #if DEBUG
    @State private var debugOpened = false
    #endif

    struct CaptureRequest: Identifiable { let id = UUID(); var day: Date; var typing: Bool }

    private var cal: Calendar { .current }
    private var today: Date { cal.startOfDay(for: Date()) }
    private var tomorrow: Date { cal.date(byAdding: .day, value: 1, to: today) ?? today }
    private func tasks(on d: Date) -> [DayTask] { all.filter { cal.isDate($0.day, inSameDayAs: d) } }
    private var isToday: Bool { cal.isDate(selected, inSameDayAs: today) }
    private var isTomorrow: Bool { cal.isDate(selected, inSameDayAs: tomorrow) }
    private var isCustom: Bool { !isToday && !isTomorrow }

    var body: some View {
        let list = tasks(on: selected)
        let left = list.filter { !$0.done }.count
        VStack(alignment: .leading, spacing: 14) {
            dayChips

            // a slim summary row: small ring, one line, and the three actions
            HStack(spacing: 12) {
                ZStack {
                    ActivityRing(progress: list.isEmpty ? 0 : Double(list.count - left) / Double(list.count), lineWidth: 6)
                    Text("\(list.count - left)/\(list.count)").font(Theme.font(12, .bold)).foregroundStyle(Theme.ink)
                }
                .frame(width: 48, height: 48)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(list.count - left) of \(list.count) tasks done")

                Text(isToday ? "It's \(today.formatted(.dateTime.weekday(.wide)))" : selected.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                    .font(Theme.font(17, .bold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    smallButton("mic.fill", filled: true, label: isToday ? "Say your tasks" : "Say tasks for that day") { capture = .init(day: selected, typing: false) }
                    smallButton("plus", filled: false, label: "Type a task") { capture = .init(day: selected, typing: true) }
                    smallButton("chart.bar.fill", filled: false, label: "History") { showHistory = true }
                }
            }
            .padding(.vertical, 4)

            if showWeek { week } else { dayList(list) }
        }
        .sheet(item: $capture) { TaskCaptureSheet(defaultDay: $0.day, startTyping: $0.typing) }
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-debug-week") { showWeek = true }
            if ProcessInfo.processInfo.arguments.contains("-debug-board") { showWeek = true; DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { showBoard = true } }
            if TaskCaptureSheet.previewRipple && !debugOpened { debugOpened = true; capture = .init(day: selected, typing: false) } }
        #endif
        .sheet(isPresented: $showHistory) { TaskHistorySheet(all: all) }
        .sheet(isPresented: $pickDate) {
            NavigationStack {
                DatePicker("", selection: $selected, displayedComponents: .date).datePickerStyle(.graphical).tint(Theme.coral).padding()
                    .onChange(of: selected) { _, d in selected = cal.startOfDay(for: d); showWeek = false; pickDate = false }
                    .navigationTitle("Pick a day").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { pickDate = false }.foregroundStyle(Theme.coral) } }
                Spacer()
            }.presentationDetents([.medium]).presentationBackground(Theme.bg)
        }
    }

    private func smallButton(_ icon: String, filled: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); action() } label: {
            Image(systemName: icon).font(.system(size: 14, weight: .bold)).foregroundStyle(filled ? Theme.onAccent : Theme.coral)
                .frame(width: 34, height: 34).background(filled ? Theme.coral : Theme.coral.opacity(0.14), in: Circle())
        }.buttonStyle(.plain).accessibilityLabel(label)
    }

    private func roundButton(_ icon: String, filled: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); action() } label: {
            Image(systemName: icon).font(.system(size: 16, weight: .bold)).foregroundStyle(filled ? Theme.onAccent : Theme.coral)
                .frame(width: 40, height: 40).background(filled ? Theme.coral : Theme.coral.opacity(0.14), in: Circle())
        }.buttonStyle(.plain).accessibilityLabel(label)
    }

    private func summary(_ list: [DayTask], left: Int) -> String {
        if list.isEmpty { return isToday ? "Nothing planned for today yet." : "Nothing planned yet. Plan it now." }
        let who = isToday ? "today" : (isTomorrow ? "tomorrow" : "that day")
        if left == 0 { return isToday ? "All \(list.count) done today. Nice work, Yash." : "All \(list.count) done." }
        return "\(left) thing\(left == 1 ? "" : "s") to do \(who) · \(list.count - left) done"
    }

    // MARK: Day chips (today first, then tomorrow for planning ahead, the week, any date)

    private var dayChips: some View {
        HStack(spacing: 8) {
            chip("Today", icon: "sun.max", on: !showWeek && isToday) { selected = today; showWeek = false }
            chip("Tomorrow", icon: "sunrise", on: !showWeek && isTomorrow) { selected = tomorrow; showWeek = false }
            if isCustom && !showWeek { chip(selected.formatted(.dateTime.weekday(.abbreviated)), icon: "calendar.day.timeline.left", on: true) {} }
            chip("Week", icon: "rectangle.split.3x1", on: showWeek) { showWeek = true }
            chip("Pick", icon: "calendar", on: false) { pickDate = true }
        }
        .padding(.top, 12)
    }

    /// Same look as the Morning / Afternoon row on the Good tab: an icon over a label, no boxes.
    private func chip(_ title: String, icon: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); withAnimation(.snappy) { action() } } label: {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 24, weight: .regular)).frame(height: 28)
                Text(title).font(Theme.font(12, on ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.8)
                Circle().fill(on ? Theme.coral : .clear).frame(width: 5, height: 5)
            }
            .foregroundStyle(on ? Theme.coral : Theme.sub)
            .frame(maxWidth: .infinity, minHeight: 58)
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title).accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: Day list

    @ViewBuilder private func dayList(_ list: [DayTask]) -> some View {
        let overdue = isToday ? all.filter { $0.day < today && !$0.done }.sorted { $0.day < $1.day } : []
        if list.isEmpty && overdue.isEmpty {
            Text(isToday ? "Tap the mic and say it: “Task one, meeting at 12:30. Task two, buy milk.” I'll make separate tasks, and ring you at the time."
                         : "Planning ahead? Tap the mic and say what you'll do.")
                .font(Theme.font(15, .medium)).foregroundStyle(Theme.sub).padding(.vertical, 20)
        }
        // the same day panel as the week board, full width: weekday + date on top, then the tasks, then Add
        let sorted = list.sorted { ($0.done ? 1 : 0, $0.remindMinutes ?? 24 * 60, $0.order) < ($1.done ? 1 : 0, $1.remindMinutes ?? 24 * 60, $1.order) }
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(isToday ? "Today" : selected.formatted(.dateTime.weekday(.abbreviated))).font(Theme.font(12, .bold)).textCase(.uppercase).foregroundStyle(isToday ? Theme.coral : Theme.sub)
                    Text(selected.formatted(.dateTime.day().month(.abbreviated))).font(Theme.font(20)).foregroundStyle(Theme.ink)
                }
                Spacer()
                if !list.isEmpty { Text("\(list.filter(\.done).count)/\(list.count)").font(Theme.font(12, .semibold)).foregroundStyle(Theme.sub) }
            }
            ForEach(sorted) { TaskCard(task: $0, compact: true) }
            Button { Haptic.tap(); capture = .init(day: selected, typing: true) } label: {
                Label("Add", systemImage: "plus").font(Theme.font(13)).frame(maxWidth: .infinity)
            }.buttonStyle(.plain).foregroundStyle(Theme.sub).padding(.vertical, 6)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .topLeading)
        .background(isToday ? Color.white.opacity(0.16) : Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(isToday ? Color.white.opacity(0.7) : .clear, lineWidth: 1))
        if !overdue.isEmpty {
            Text("Not done earlier").font(Theme.font(14)).foregroundStyle(Theme.sub).padding(.top, 8)
            VStack(spacing: 8) {
                ForEach(overdue) { t in TaskCard(task: t, subtitle: t.day.formatted(.dateTime.weekday(.wide)), moveToToday: true) }
            }
        }
    }

    // MARK: Week board

    private var week: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Next 7 days").font(Theme.font(15, .semibold)).foregroundStyle(Theme.sub)
                Spacer()
                Button { Haptic.tap(); showBoard = true } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.coral)
                        .frame(width: 34, height: 34).background(Theme.coral.opacity(0.14), in: Circle())
                }.buttonStyle(.plain).accessibilityLabel("Open the full board")
            }
            WeekBoard(wide: false)
        }
        .fullScreenCover(isPresented: $showBoard) { TaskBoardScreen() }
    }
}

/// The Kanban of day columns, starting from today (today is the first, active column).
struct WeekBoard: View {
    var wide: Bool
    @Query(sort: \DayTask.order) private var all: [DayTask]
    @State private var capture: TasksTab.CaptureRequest?
    @State private var openDay: IdentifiableDay?
    private var cal: Calendar { .current }
    private var today: Date { cal.startOfDay(for: Date()) }
    struct IdentifiableDay: Identifiable { let id = UUID(); let day: Date }

    var body: some View {
        let days = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: today) }
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(days, id: \.self) { d in
                    let list = all.filter { cal.isDate($0.day, inSameDayAs: d) }
                    let isTodayCol = cal.isDate(d, inSameDayAs: today)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(isTodayCol ? "Today" : d.formatted(.dateTime.weekday(.abbreviated))).font(Theme.font(12, .bold)).textCase(.uppercase).foregroundStyle(isTodayCol ? Theme.coral : Theme.sub)
                                Text(d.formatted(.dateTime.day().month(.abbreviated))).font(Theme.font(20)).foregroundStyle(Theme.ink)
                            }
                            Spacer()
                            if !list.isEmpty { Text("\(list.filter(\.done).count)/\(list.count)").font(Theme.font(12, .semibold)).foregroundStyle(Theme.sub) }
                            Button { Haptic.tap(); openDay = IdentifiableDay(day: d) } label: {
                                Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.coral)
                                    .frame(width: 26, height: 26).background(Theme.coral.opacity(0.14), in: Circle())
                            }.buttonStyle(.plain).accessibilityLabel("Expand this day")
                        }
                        if list.isEmpty { Text("Free").font(Theme.font(14, .medium)).foregroundStyle(Theme.sub).padding(.vertical, 4) }
                        ForEach(list) { TaskCard(task: $0, compact: true) }
                        Button { Haptic.tap(); capture = .init(day: d, typing: true) } label: {
                            Label("Add", systemImage: "plus").font(Theme.font(13)).frame(maxWidth: .infinity)
                        }.buttonStyle(.plain).foregroundStyle(Theme.sub).padding(.vertical, 6)
                    }
                    .padding(12).frame(width: wide ? 250 : 190, alignment: .topLeading)
                    .background(isTodayCol ? Color.white.opacity(0.16) : Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(isTodayCol ? Color.white.opacity(0.7) : .clear, lineWidth: 1))
                }
            }.padding(.vertical, 2)
        }
        .scrollClipDisabled()
        .sheet(item: $capture) { TaskCaptureSheet(defaultDay: $0.day, startTyping: $0.typing) }
        .sheet(item: $openDay) { DayExpanded(day: $0.day) }
    }
}

/// One day of the board, opened up: every task in full width, with room to add more.
struct DayExpanded: View {
    let day: Date
    @Query(sort: \DayTask.order) private var all: [DayTask]
    @State private var capture: TasksTab.CaptureRequest?
    var body: some View {
        let list = all.filter { Calendar.current.isDate($0.day, inSameDayAs: day) }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(Theme.font(26, .heavy)).foregroundStyle(.white)
                Text(list.isEmpty ? "Nothing planned yet." : "\(list.filter(\.done).count) of \(list.count) done").font(Theme.font(15, .semibold)).foregroundStyle(.white.opacity(0.75))
                ForEach(list) { TaskCard(task: $0) }
                Button { Haptic.tap(); capture = .init(day: day, typing: true) } label: {
                    Label("Add a task", systemImage: "plus").font(Theme.font(16, .bold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 52).background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }.buttonStyle(.plain)
            }.padding(20)
        }
        .background(Theme.red.ignoresSafeArea())
        .presentationDetents([.large]).presentationDragIndicator(.visible)
        .sheet(item: $capture) { TaskCaptureSheet(defaultDay: $0.day, startTyping: $0.typing) }
    }
}

/// The week board on a full screen, so you can see and adjust everything at once.
struct TaskBoardScreen: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ZStack(alignment: .top) {
            Theme.red.ignoresSafeArea()
            WeatherAmbience().ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("This week").font(Theme.font(26, .heavy)).foregroundStyle(.white)
                    Spacer()
                    Button { Haptic.tap(); dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 40, height: 40).background(.white.opacity(0.18), in: Circle())
                    }.buttonStyle(.plain).accessibilityLabel("Close")
                }
                ScrollView(.vertical, showsIndicators: false) { WeekBoard(wide: true).padding(.bottom, 40) }
            }
            .padding(.horizontal, 16).padding(.top, 12)
        }
    }
}

struct TaskCard: View {
    @Environment(\.modelContext) private var context
    let task: DayTask
    var subtitle: String? = nil
    var compact = false
    var moveToToday = false

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Button {
                Haptic.done()
                withAnimation(.snappy) { task.done.toggle(); task.doneAt = task.done ? Date() : nil }
                try? context.save(); Reminders.refresh(context)
            } label: {
                Image(systemName: task.done ? "checkmark.circle.fill" : "circle").font(.system(size: compact ? 20 : 24))
                    .foregroundStyle(task.done ? Theme.coral : Theme.sub.opacity(0.6))
            }.buttonStyle(.plain).accessibilityLabel(task.done ? "Mark not done" : "Mark done")
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title).font(Theme.font(compact ? 14 : 16, .semibold)).foregroundStyle(task.done ? Theme.sub : Theme.ink)
                    .strikethrough(task.done).multilineTextAlignment(.leading)
                if let subtitle { Text(subtitle).font(Theme.font(12, .semibold)).foregroundStyle(Theme.sub) }
                if let tl = task.timeLabel {
                    Label(tl, systemImage: "bell.fill").font(Theme.font(12, .semibold)).foregroundStyle(task.done ? Theme.sub : Theme.coral)
                }
            }
            Spacer(minLength: 0)
            if moveToToday {
                Button("Today") { task.day = Calendar.current.startOfDay(for: Date()); try? context.save(); Reminders.refresh(context) }
                    .font(Theme.font(13)).foregroundStyle(Theme.coral).buttonStyle(.plain)
            }
        }
        .padding(compact ? 9 : 13)
        .background(compact ? Theme.bg : Theme.card, in: RoundedRectangle(cornerRadius: compact ? 12 : 16, style: .continuous))
        .contextMenu {
            ForEach(nextDays(), id: \.self) { d in
                Button("Move to \(d.formatted(.dateTime.weekday(.wide)))") { task.day = d; try? context.save(); Reminders.refresh(context) }
            }
            if task.remindMinutes != nil {
                Button("Remove reminder") { task.remindMinutes = nil; try? context.save(); Reminders.refresh(context) }
            }
            Button("Delete", role: .destructive) { context.delete(task); try? context.save(); Reminders.refresh(context) }
        }
    }

    private func nextDays() -> [Date] {
        let cal = Calendar.current, t = cal.startOfDay(for: Date())
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: t) }.filter { !cal.isDate($0, inSameDayAs: task.day) }
    }
}

// MARK: Capture (voice or typing) → review → create

struct TaskCaptureSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var existing: [DayTask]
    let defaultDay: Date
    let startTyping: Bool

    private struct Draft: Identifiable, Equatable { var id = UUID(); var text: String; var time: Date? = nil }
    @StateObject private var speech = SpeechCapture()
    @State private var phase: Phase = .listening
    @State private var drafts: [Draft] = []
    @State private var day = Date()
    @State private var heard = ""
    private enum Phase { case listening, review }
    #if DEBUG
    static let previewRipple = ProcessInfo.processInfo.arguments.contains("-debug-ripple")      // simulator has no microphone
    #else
    static let previewRipple = false
    #endif

    var body: some View {
        NavigationStack {
            Group { phase == .listening ? AnyView(listening) : AnyView(review) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.bg.ignoresSafeArea())
                .navigationTitle(phase == .listening ? "Say your tasks" : "Your tasks").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { speech.cancel(); dismiss() }.foregroundStyle(Theme.coral).bold() } }
        }
        .presentationDetents([.large]).presentationBackground(Theme.bg)
        .onAppear {
            day = defaultDay
            speech.onFinished = { text in heard = text; finishListening(text) }
            if startTyping { drafts = [Draft(text: "")]; phase = .review } else if !Self.previewRipple { Task { await speech.start() } }
        }
        .onDisappear { speech.cancel() }
    }

    private var listening: some View {
        VStack(spacing: 22) {
            Spacer()
            RippleMic(level: CGFloat(speech.level), active: speech.isListening || Self.previewRipple)
                .frame(height: 260)
            Text(speech.isListening ? "Listening…" : "Getting ready…").font(Theme.font(14)).foregroundStyle(Theme.coral)
            Text(speech.transcript.isEmpty ? "Try: “Task one, call the bank. Task two, buy milk. Task three…”" : speech.transcript)
                .font(Theme.font(18, .semibold)).foregroundStyle(speech.transcript.isEmpty ? Theme.sub : Theme.ink)
                .multilineTextAlignment(.center).padding(.horizontal, 24)
            if let m = speech.errorMessage { Text(m).font(Theme.font(14)).foregroundStyle(.white).padding(.horizontal, 24).multilineTextAlignment(.center) }
            if speech.permission == .denied {
                Text("Microphone or speech access is off. Turn it on in Settings, or type instead.").font(Theme.font(14)).foregroundStyle(.white).padding(.horizontal, 24).multilineTextAlignment(.center)
            }
            Spacer()
            VStack(spacing: 10) {
                Button { speech.stop(); if speech.transcript.isEmpty { finishListening("") } } label: {
                    Text("Done talking").font(Theme.font(17)).foregroundStyle(Theme.onAccent).frame(maxWidth: .infinity).frame(height: 54)
                        .background(Theme.coral, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                Button("Type instead") { speech.cancel(); drafts = [Draft(text: "")]; phase = .review }.font(Theme.font(15)).foregroundStyle(Theme.sub)
            }.buttonStyle(.plain).padding(.horizontal, 20).padding(.bottom, 20)
        }
    }

    private var review: some View {
        ScrollView {
            VStack(spacing: 12) {
                if !heard.isEmpty {
                    Text("I heard: “\(heard)”").font(Theme.font(13, .medium)).foregroundStyle(Theme.sub).frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack {
                    Text("For").font(Theme.font(16, .semibold)).foregroundStyle(Theme.sub)
                    Spacer()
                    Picker("", selection: $day) {
                        ForEach(0..<8, id: \.self) { i in
                            let d = Calendar.current.date(byAdding: .day, value: i, to: Calendar.current.startOfDay(for: Date()))!
                            Text(i == 0 ? "Today" : (i == 1 ? "Tomorrow" : d.formatted(.dateTime.weekday(.wide)))).tag(d)
                        }
                    }.tint(Theme.coral)
                }
                .padding(.horizontal, 16).frame(height: 52).background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                ForEach($drafts) { $d in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            TextField("What needs doing?", text: $d.text, axis: .vertical).font(Theme.font(16, .semibold))
                            Button { drafts.removeAll { $0.id == d.id } } label: { Image(systemName: "minus.circle.fill").foregroundStyle(Theme.sub.opacity(0.6)) }.buttonStyle(.plain)
                        }
                        if let t = d.time {
                            HStack {
                                Image(systemName: "bell.fill").foregroundStyle(Theme.coral)
                                Text("Remind me at").font(Theme.font(14, .semibold)).foregroundStyle(Theme.sub)
                                DatePicker("", selection: Binding(get: { t }, set: { d.time = $0 }), displayedComponents: .hourAndMinute).labelsHidden().tint(Theme.coral)
                                Spacer()
                                Button { d.time = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.sub.opacity(0.6)) }.buttonStyle(.plain)
                            }
                        } else {
                            Button { Haptic.tap(); d.time = Self.defaultTime() } label: {
                                Label("Remind me at a time", systemImage: "bell").font(Theme.font(14)).foregroundStyle(Theme.coral)
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(14).background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                Button { drafts.append(Draft(text: "")) } label: { Label("Add another", systemImage: "plus").font(Theme.font(15)).foregroundStyle(Theme.coral) }
                    .buttonStyle(.plain).padding(.top, 4)

                let n = drafts.filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }.count
                Button(action: save) {
                    Text(n == 0 ? "Add tasks" : "Add \(n) task\(n == 1 ? "" : "s")").font(Theme.font(17)).foregroundStyle(Theme.onAccent).frame(maxWidth: .infinity).frame(height: 54)
                        .background(n == 0 ? Theme.sub.opacity(0.45) : Theme.coral, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }.buttonStyle(.plain).disabled(n == 0).padding(.top, 8)
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    static func time(minutes: Int) -> Date { Calendar.current.date(byAdding: .minute, value: minutes, to: Calendar.current.startOfDay(for: Date())) ?? Date() }
    /// Next round half hour, a sensible starting point for the picker.
    static func defaultTime() -> Date {
        let c = Calendar.current, now = Date()
        let m = c.component(.hour, from: now) * 60 + (c.component(.minute, from: now) / 30 + 1) * 30
        return time(minutes: min(m, 23 * 60 + 30))
    }

    private func finishListening(_ text: String) {
        let r = TaskDictation.parse(text)
        if r.dayMentioned { day = r.day }
        drafts = r.titles.enumerated().map { i, t in
            Draft(text: t, time: (i < r.minutes.count ? r.minutes[i] : nil).map { Self.time(minutes: $0) })
        }
        if drafts.isEmpty { drafts = [Draft(text: "")] }
        withAnimation { phase = .review }
    }

    private func save() {
        let cal = Calendar.current
        var order = existing.filter { cal.isDate($0.day, inSameDayAs: day) }.count
        for d in drafts {
            let t = d.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { continue }
            let mins = d.time.map { Calendar.current.component(.hour, from: $0) * 60 + Calendar.current.component(.minute, from: $0) }
            context.insert(DayTask(title: t, day: day, order: order, remindMinutes: mins)); order += 1
        }
        try? context.save(); Haptic.done()
        Task { await Reminders.requestAuthorization(); Reminders.refresh(context) }
        dismiss()
    }
}


/// Expanding rings around the mic that pulse while it listens and swell with your voice.
struct RippleMic: View {
    let level: CGFloat
    let active: Bool
    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<4, id: \.self) { i in
                    let phase = (t * 0.55 + Double(i) / 4).truncatingRemainder(dividingBy: 1)
                    let boost = 1 + level * 0.9
                    Circle().stroke(Theme.coral.opacity((1 - phase) * (active ? 0.55 : 0.15)), lineWidth: 2.5)
                        .frame(width: 96, height: 96)
                        .scaleEffect(CGFloat(1 + phase * 1.9) * boost)
                }
                Circle().fill(Theme.coral.opacity(0.18)).frame(width: 120 + level * 60, height: 120 + level * 60)
                Circle().fill(Theme.coral).frame(width: 96, height: 96)
                    .scaleEffect(1 + level * 0.12)
                Image(systemName: "mic.fill").font(.system(size: 36, weight: .bold)).foregroundStyle(Theme.onAccent)
            }
            .animation(.easeOut(duration: 0.1), value: level)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityLabel(active ? "Listening" : "Microphone")
    }
}


/// Apple-Fitness-style ring: fills as tasks get done, and glows a little brighter once it closes.
struct ActivityRing: View {
    let progress: Double
    var lineWidth: CGFloat = 16
    var body: some View {
        let p = min(max(progress, 0), 1)
        ZStack {
            Circle().stroke(Theme.coral.opacity(0.16), lineWidth: lineWidth)
            Circle().trim(from: 0, to: p == 0 ? 0.0001 : p)
                .stroke(AngularGradient(colors: [Color.white.opacity(0.55), Color.white, Color.white], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(p, 0.01))),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(p == 0 ? 0 : 1)
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: p)
        }
        .padding(lineWidth / 2)
    }
}

/// A month of rings: one per day, filled by how many of that day's tasks were done.
struct TaskHistorySheet: View {
    let all: [DayTask]
    @Environment(\.dismiss) private var dismiss
    @State private var monthStart = Calendar.current.dateInterval(of: .month, for: Date())!.start
    private var cal: Calendar { .current }

    var body: some View {
        let range = cal.range(of: .day, in: .month, for: monthStart) ?? 1..<31
        let lead = (cal.component(.weekday, from: monthStart) - cal.firstWeekday + 7) % 7
        let days: [Date?] = Array(repeating: nil, count: lead) + range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: monthStart) }
        let monthTasks = all.filter { cal.isDate($0.day, equalTo: monthStart, toGranularity: .month) }
        let done = monthTasks.filter(\.done).count
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                        Spacer()
                        Text(monthStart.formatted(.dateTime.month(.wide).year())).font(Theme.font(20))
                        Spacer()
                        Button { shift(1) } label: { Image(systemName: "chevron.right") }
                    }.foregroundStyle(Theme.ink).padding(.horizontal, 4)

                    Text(monthTasks.isEmpty ? "No tasks this month." : "\(done) of \(monthTasks.count) tasks done this month")
                        .font(Theme.font(15, .semibold)).foregroundStyle(Theme.sub)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 10) {
                        ForEach(Array(cal.veryShortWeekdaySymbols.enumerated()), id: \.offset) { i, w in
                            Text(cal.veryShortWeekdaySymbols[(i + cal.firstWeekday - 1) % 7]).font(Theme.font(11)).foregroundStyle(Theme.sub)
                        }
                        ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                            if let d {
                                let list = all.filter { cal.isDate($0.day, inSameDayAs: d) }
                                let f = list.isEmpty ? 0 : Double(list.filter(\.done).count) / Double(list.count)
                                ZStack {
                                    ActivityRing(progress: f, lineWidth: 5)
                                    Text(d.formatted(.dateTime.day())).font(Theme.font(12, .semibold))
                                        .foregroundStyle(cal.isDateInToday(d) ? Theme.coral : Theme.ink)
                                }.frame(height: 42)
                            } else { Color.clear.frame(height: 42) }
                        }
                    }
                    .padding(14).background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }.padding(20)
            }
            .background(Theme.bg)
            .navigationTitle("History").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.foregroundStyle(Theme.coral) } }
        }
    }
    private func shift(_ m: Int) { Haptic.tap(); monthStart = cal.date(byAdding: .month, value: m, to: monthStart) ?? monthStart }
}

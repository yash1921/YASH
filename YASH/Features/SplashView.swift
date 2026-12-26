import SwiftUI
import AudioToolbox

/// Red opening screen: a bold message types itself out like code, with a key-press tick for every
/// character. When it has finished, a button takes you into the app, so you can read it first.
/// A different message every launch. Tapping the screen while it types finishes the text at once.
struct SplashView: View {
    let onDone: () -> Void
    @State private var text = SplashView.format(SplashContent.next())
    @State private var showColors = false
    @AppStorage("yash.palette") private var palette = 0
    @State private var typed = 0
    @State private var typingDone = false
    @State private var task: Task<Void, Never>?
    @State private var wakeAt: Date?
    @State private var typingStarted = false

    /// The whole message is laid out at once with the untyped part clear, so nothing wraps differently or
    /// shifts while it types. The newest characters fade in for a soft typed feel.
    /// "Yash..." on its own line, then the message in quotation marks.
    static func format(_ lines: [String]) -> String {
        guard lines.count > 1 else { return lines.joined(separator: "\n") }
        let head = lines[0].trimmingCharacters(in: CharacterSet(charactersIn: ".,!? ")) + "..."
        let words = lines.dropFirst().joined(separator: " ").split(separator: " ").map(String.init)
        guard words.count >= 2 else { return head + "\n\u{201C}" + words.joined(separator: " ") + "\u{201D}" }
        // the quote always sits on exactly two lines, split as evenly as the words allow
        var best = 1, bestScore = Int.max
        for k in 1..<words.count {
            let score = max(words[..<k].joined(separator: " ").count, words[k...].joined(separator: " ").count)
            if score < bestScore { best = k; bestScore = score }
        }
        let l1 = "\u{201C}" + words[..<best].joined(separator: " ")
        let l2 = words[best...].joined(separator: " ") + "\u{201D}"
        return [head, l1, l2].joined(separator: "\n")
    }

    private var headLength: Int { text.firstIndex(of: "\n").map { text.distance(from: text.startIndex, to: $0) } ?? 0 }

    /// Quote size: as big as fits on two centred lines.
    private var quoteSize: CGFloat {
        let longest = text.split(separator: "\n").dropFirst().map(\.count).max() ?? 20
        return min(26, 300 / (CGFloat(max(longest, 1)) * 0.56))
    }

    private func message() -> AttributedString {
        var out = AttributedString()
        let hl = headLength
        for (i, c) in text.enumerated() {
            var piece = AttributedString(String(c))
            let age = typed - 1 - i                      // 0 = the character just typed
            let a: Double = age < 0 ? 0 : (age == 0 ? 0.35 : (age == 1 ? 0.7 : 1))
            let isHead = i < hl
            piece.foregroundColor = .white.opacity(isHead ? a * 0.55 : a)
            piece.font = isHead ? Theme.font(15, .heavy) : Theme.font(quoteSize, .heavy)
            out += piece
        }
        return out
    }

    private var messageBlock: some View {
        Text(message())
            .lineSpacing(8)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(text)
    }

    var body: some View {
        ZStack {
            Theme.red.ignoresSafeArea()
            WeatherAmbience()
            messageBlock.padding(.horizontal, 28)                     // dead centre of the screen
            VStack(spacing: 0) {
                YashLogo().foregroundStyle(.white).frame(width: 46, height: 30)
                    .padding(14).contentShape(Rectangle())
                    .onTapGesture { Haptic.tap(); withAnimation(.easeInOut(duration: 0.3)) { Palettes.cycle() } }
                    .onLongPressGesture(minimumDuration: 0.4) { Haptic.press(); withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { showColors = true } }
                    .accessibilityLabel("Yash. Tap for the next colour, press and hold to choose one").accessibilityAddTraits(.isButton)
                    .frame(maxWidth: .infinity, alignment: .center)
                Spacer()
                Button {
                    Haptic.press(); onDone()
                } label: {
                    Text("Let's go").font(Theme.font(18, .heavy)).foregroundStyle(Theme.red)
                        .frame(maxWidth: .infinity).frame(height: 56).background(.white, in: Capsule())
                }
                .buttonStyle(.plain)
                .opacity(typingDone ? 1 : 0).offset(y: typingDone ? 0 : 12)
                .disabled(!typingDone)
                .accessibilityHidden(!typingDone)
            }
            .padding(28)
        }
        .contentShape(Rectangle())
        .onTapGesture { if !typingDone { finishTyping() } }
        .overlay(alignment: .top) { ColorMenuOverlay(showColors: $showColors, centered: true) }
        .animation(.easeInOut(duration: 0.3), value: palette)
        .onAppear { start(); if ProcessInfo.processInfo.arguments.contains("-debug-splashmenu") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { showColors = true } } }
        .onDisappear { task?.cancel() }
    }

    private func start() {
        Haptic.key()   // wake the Taptic Engine
        wakeAt = Date()                                               // the dog starts walking in
        task = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            typingStarted = true
            let chars = Array(text)
            for i in 1...chars.count {
                if Task.isCancelled { return }
                typed = i
                let c = chars[i - 1]
                if c == "\n" { Haptic.key(strong: true); TypeSound.key(strong: true) } else if c != " " { Haptic.key(); TypeSound.key() }
                // a human rhythm: small random jitter, a beat after words and punctuation
                var ms = Double.random(in: 58...92)
                if c == " " { ms += 28 } else if c == "." || c == "," { ms += 180 } else if c == "\n" { ms = 450 }
                try? await Task.sleep(nanoseconds: UInt64(ms * 1_000_000))
            }
            withAnimation(.easeOut(duration: 0.35)) { typingDone = true }
        }
    }

    private func finishTyping() {
        task?.cancel(); typed = text.count; typingStarted = true; if wakeAt == nil { wakeAt = Date() }
        withAnimation(.easeOut(duration: 0.35)) { typingDone = true }
    }
}

/// The soft keyboard "tock" for each typed character (the system keyboard click; follows the silent switch).
enum TypeSound {
    static func key(strong: Bool = false) { AudioServicesPlaySystemSound(strong ? 1105 : 1104) }
}

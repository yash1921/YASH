import Foundation

/// Rotating copy. Each pool returns something different from the last one shown.
enum Rotation {
    static func pick<T>(_ pool: [T], key: String) -> T {
        let ud = UserDefaults.standard
        let last = ud.integer(forKey: key) - 1          // stored +1 so 0 means "none yet"
        var i = Int.random(in: 0..<pool.count)
        if pool.count > 1, i == last { i = (i + 1 + Int.random(in: 0..<(pool.count - 1))) % pool.count }
        ud.set(i + 1, forKey: key)
        return pool[i]
    }
}

enum SplashContent {
    static let messages: [[String]] = [
        ["Yash.", "Nobody is coming to save your day.", "Go do it."],
        ["Yash.", "You said you would.", "So do it today."],
        ["Wake up, Yash.", "Your future self is watching.", "Don't let them down."],
        ["Yash, listen.", "Motivation is a mood.", "Discipline is a decision."],
        ["Hey Yash.", "Small reps. Every day.", "That's the whole secret."],
        ["Yash.", "Comfort is a quiet thief.", "Take today back."],
        ["Yash.", "The person you want to be", "is built today. Not someday."],
        ["Yash.", "Tired? Good.", "Do it tired."],
        ["Mindset check, Yash.", "Strong mind. Strong day.", "Start now."],
        ["Yash.", "Don't negotiate with yourself.", "Just begin."],
        ["Yash.", "One more day. One more rep.", "No excuses."],
        ["Yash.", "You are one habit away", "from a different life."],
        ["Yash.", "Do the hard thing first.", "The rest gets easy."],
        ["Yash.", "Your habits are voting", "for who you become."],
        ["Yash.", "You don't need more time.", "You need to start."],
        ["Yash.", "Skip the scroll.", "Show up for yourself."],
        ["Yash.", "Strong mindset. Clean habits.", "Zero drama. Go."],
        ["Yash.", "Missed yesterday?", "Doesn't matter. Today is open."],
        ["Yash.", "Be harder to beat", "than your excuses."],
        ["Yash.", "Nobody remembers the plan.", "They remember what you did."],
        ["Yash.", "Pressure is a privilege.", "Handle it."],
        ["Yash.", "Win the morning.", "Win the day. Repeat."],
        ["Yash.", "Your mood is not the boss.", "Your word is."],
        ["Yash.", "Be the person who shows up", "when it's boring."],
    ]
    static func next() -> [String] { Rotation.pick(messages, key: "yash.splash.last") }
}

enum QuoteContent {
    static let quotes: [String] = [
        "Discipline is choosing what you want most over what you want now.",
        "You don't have to feel ready. You just have to start.",
        "Small things, done daily, quietly change everything.",
        "The streak is built on the days you didn't feel like it.",
        "Do today what your future self will thank you for.",
        "Progress, not perfection. Then progress again.",
        "A strong mind is trained like a muscle: one rep at a time.",
        "Don't wait for motivation. Build the habit and let it carry you.",
        "Every square you fill is a vote for the person you're becoming.",
        "Be consistent when it's boring. That's where it's won.",
        "Your only competition is who you were yesterday.",
        "Start where you are. Use what you have. Do what you can.",
        "Hard days count double. Show up anyway.",
        "You are one decision away from a better day.",
        "The best time to begin was yesterday. The next best is now.",
        "Quit the habit that quits on you.",
        "Calm mind, steady hands, repeat daily.",
        "Skip the excuse. Keep the promise.",
        "What you do every day matters more than what you do once in a while.",
        "Be proud of the work nobody sees.",
        "Today's effort is tomorrow's ease.",
        "Fall seven times. Fill the square the eighth.",
        "Energy follows action. Move first.",
        "Make the next right choice. Then the next.",
    ]
    static func next() -> String { Rotation.pick(quotes, key: "yash.quote.last") }
}

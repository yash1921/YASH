import Foundation
import SwiftData

enum SavedCategory: String, CaseIterable, Identifiable {
    case motivation, fitness, learning, watch, other
    var id: String { rawValue }
    var label: String {
        switch self { case .motivation: "Motivation"; case .fitness: "Fitness"; case .learning: "Learning"; case .watch: "Watch later"; case .other: "Other" }
    }
    var symbol: String {
        switch self { case .motivation: "flame.fill"; case .fitness: "figure.run"; case .learning: "book.fill"; case .watch: "play.rectangle.fill"; case .other: "tray.fill" }
    }
}

enum SavedSource: String {
    case instagram, youtube, web
    var symbol: String { switch self { case .instagram: "camera.fill"; case .youtube: "play.rectangle.fill"; case .web: "link" } }
    var label: String { switch self { case .instagram: "Instagram"; case .youtube: "YouTube"; case .web: "Web" } }
}

/// A link kept for later (an Instagram post, a YouTube video or playlist, any page).
@Model final class SavedItem {
    var id: UUID = UUID()
    var createdAt: Date = Date()
    var urlString: String = ""
    var title: String = ""
    var categoryRaw: String = "other"
    var done: Bool = false          // watched / read
    var category: SavedCategory { get { SavedCategory(rawValue: categoryRaw) ?? .other } set { categoryRaw = newValue.rawValue } }
    var source: SavedSource { SavedLink.source(of: urlString) }
    var url: URL? { SavedLink.url(from: urlString) }
    init(urlString: String, title: String, category: SavedCategory) {
        self.urlString = urlString; self.title = title; self.categoryRaw = category.rawValue
    }
}

enum SavedLink {
    /// Accepts a pasted link with or without the scheme. Returns nil for text that is not a link.
    static func url(from raw: String) -> URL? {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !t.contains(" ") else { return nil }
        let full = t.lowercased().hasPrefix("http") ? t : "https://" + t
        guard let u = URL(string: full), let h = u.host, h.contains(".") else { return nil }
        return u
    }
    static func source(of raw: String) -> SavedSource {
        let h = (url(from: raw)?.host ?? "").lowercased()
        if h.contains("instagram.com") { return .instagram }
        if h.contains("youtube.com") || h.contains("youtu.be") { return .youtube }
        return .web
    }
    static func defaultCategory(for raw: String) -> SavedCategory { source(of: raw) == .youtube ? .watch : .other }
    static func defaultTitle(for raw: String) -> String {
        guard let u = url(from: raw) else { return raw }
        let host = (u.host ?? "").replacingOccurrences(of: "www.", with: "")
        switch source(of: raw) {
        case .instagram: return u.path.contains("/reel") ? "Instagram reel" : "Instagram post"
        case .youtube: return u.path.contains("playlist") || (u.query ?? "").contains("list=") && !(u.query ?? "").contains("v=") ? "YouTube playlist" : "YouTube video"
        case .web: return host
        }
    }
}

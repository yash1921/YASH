import Foundation
import SwiftData

/// Something you are learning (e.g. "Painting"): its own tracked thing, separate from daily tasks.
@Model final class Roadmap {
    var id: UUID = UUID()
    var title: String = ""
    var tag: String = ""
    var icon: String = ""
    var createdAt: Date = Date()
    var startDate: Date = Date()
    var endDate: Date?
    /// Which soft colour this roadmap wears, so several cards look different from each other.
    var accent: Int = 0
    @Relationship(deleteRule: .cascade, inverse: \RoadmapStep.roadmap) var steps: [RoadmapStep] = []

    init(title: String, tag: String = "", icon: String = "", startDate: Date = Date(), endDate: Date? = nil, accent: Int = 0) {
        self.startDate = startDate; self.endDate = endDate; self.accent = accent
        self.title = title
        self.tag = tag.isEmpty ? title : tag
        self.icon = icon.isEmpty ? RoadmapIcons.suggest(for: title) : icon
    }

    var ordered: [RoadmapStep] { steps.sorted { $0.order < $1.order } }
    var doneCount: Int { steps.filter(\.done).count }
    var progress: Double { steps.isEmpty ? 0 : Double(doneCount) / Double(steps.count) }
    var next: RoadmapStep? { ordered.first { !$0.done } }
    var finished: Bool { !steps.isEmpty && doneCount == steps.count }
    /// Whole days from today to the end date (negative once it has passed); nil when there is no end date.
    var daysLeft: Int? {
        guard let e = endDate else { return nil }
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: e)).day
    }
    /// Soft colours a roadmap can wear (no pink).
    static let accentIndices = [0, 1, 2, 4, 5, 6, 7]
    var accentColorIndex: Int { Self.accentIndices[abs(accent) % Self.accentIndices.count] }
    /// Old roadmaps saved before tags existed have empty values; fall back so they look right.
    var shownTag: String { tag.isEmpty ? title : tag }
    var shownIcon: String { icon.isEmpty ? RoadmapIcons.suggest(for: title) : icon }
}

@Model final class RoadmapStep {
    var id: UUID = UUID()
    var title: String = ""
    var order: Int = 0
    var done: Bool = false
    var doneAt: Date?
    var resources: [StepResource] = []
    var roadmap: Roadmap?

    init(title: String, order: Int) { self.title = title; self.order = order }
}

/// A link or a file (PDF, image, anything) attached to a step.
struct StepResource: Codable, Hashable, Identifiable {
    enum Kind: String, Codable { case link, file }
    var id: UUID = UUID()
    var kind: Kind = .link
    var title: String = ""
    /// For links: the web address. For files: the saved file name inside the app's RoadmapFiles folder.
    var value: String = ""

    var host: String {
        guard kind == .link, let h = URL(string: value)?.host else { return kind == .file ? ext.uppercased() : "" }
        return h.replacingOccurrences(of: "www.", with: "")
    }
    var ext: String { (value as NSString).pathExtension.lowercased() }

    /// The icon that suits what this is.
    var symbol: String {
        if kind == .link {
            let h = host.lowercased()
            if h.contains("youtube") || h.contains("youtu.be") || h.contains("vimeo") { return "play.rectangle.fill" }
            return "link"
        }
        switch ext {
        case "pdf": return "doc.richtext.fill"
        case "png", "jpg", "jpeg", "heic", "gif", "webp": return "photo.fill"
        case "mp4", "mov", "m4v": return "film.fill"
        case "mp3", "m4a", "wav": return "waveform"
        default: return "doc.fill"
        }
    }

    var fileURL: URL? { kind == .file ? StepResource.folder.appendingPathComponent(value) : nil }

    static var folder: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("RoadmapFiles", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    /// Pulls web addresses out of a pasted line, leaving the plain title and the links as resources.
    static func extract(from line: String) -> (title: String, links: [StepResource]) {
        guard let det = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return (line, []) }
        let ns = line as NSString
        let hits = det.matches(in: line, range: NSRange(location: 0, length: ns.length))
        var title = line
        var links: [StepResource] = []
        for h in hits.reversed() {
            guard let url = h.url, url.scheme?.hasPrefix("http") == true else { continue }
            let raw = ns.substring(with: h.range)
            title = title.replacingOccurrences(of: raw, with: "")
            var r = StepResource(); r.kind = .link; r.value = url.absoluteString
            r.title = url.host?.replacingOccurrences(of: "www.", with: "") ?? "Link"
            links.insert(r, at: 0)
        }
        var t = title.replacingOccurrences(of: "()", with: "").replacingOccurrences(of: "[]", with: "")
        t = t.trimmingCharacters(in: CharacterSet(charactersIn: " -–—:|,(["))
        return (t.isEmpty ? line : t, links)
    }
}

enum RoadmapIcons {
    static let options = ["paintbrush.pointed.fill", "pencil.and.outline", "guitars.fill", "music.note", "chevron.left.forwardslash.chevron.right",
                          "globe", "book.fill", "fork.knife", "figure.run", "camera.fill", "chart.line.uptrend.xyaxis", "graduationcap.fill"]

    static func suggest(for text: String) -> String {
        let t = text.lowercased()
        let map: [(String, [String])] = [
            ("paintbrush.pointed.fill", ["paint", "art", "colour", "color"]),
            ("pencil.and.outline", ["draw", "sketch", "design"]),
            ("guitars.fill", ["guitar", "piano", "drum", "violin"]),
            ("music.note", ["music", "sing", "song"]),
            ("chevron.left.forwardslash.chevron.right", ["code", "swift", "python", "program", "web", "app", "sql"]),
            ("globe", ["language", "spanish", "french", "german", "japanese", "english", "hindi"]),
            ("book.fill", ["read", "writing", "write", "book"]),
            ("fork.knife", ["cook", "bake", "recipe", "food"]),
            ("figure.run", ["run", "fitness", "gym", "yoga", "workout", "swim"]),
            ("camera.fill", ["photo", "video", "film", "edit"]),
            ("chart.line.uptrend.xyaxis", ["invest", "finance", "money", "stock", "business"]),
        ]
        for (symbol, keys) in map where keys.contains(where: { t.contains($0) }) { return symbol }
        return "graduationcap.fill"
    }
}

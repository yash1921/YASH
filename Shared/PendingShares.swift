import Foundation

/// A link sent to YASH from the share sheet (Instagram, YouTube, Safari...). The share extension only
/// writes these to the App Group; the app moves them into the Saved tab the next time it opens.
struct PendingShare: Codable, Equatable {
    var id = UUID()
    var urlString: String
    var title: String
    var date = Date()
}

enum PendingShares {
    private static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetSnapshot.groupID)?.appendingPathComponent("pending-shares.json")
    }

    private static func read() -> [PendingShare] {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([PendingShare].self, from: data)) ?? []
    }

    @discardableResult
    static func add(urlString: String, title: String) -> Bool {
        guard let url = fileURL else { return false }
        var all = read()
        guard !all.contains(where: { $0.urlString == urlString }) else { return true }
        all.append(PendingShare(urlString: urlString, title: title))
        guard let data = try? JSONEncoder().encode(all) else { return false }
        return (try? data.write(to: url, options: .atomic)) != nil
    }

    /// Takes everything waiting and clears the file.
    static func drain() -> [PendingShare] {
        let all = read()
        if !all.isEmpty, let url = fileURL { try? FileManager.default.removeItem(at: url) }
        return all
    }
}

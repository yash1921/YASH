import Foundation
import SwiftData

/// Moves links sent from the share sheet into the Saved tab.
@MainActor enum SavedIngest {
    @discardableResult
    static func run(_ context: ModelContext) -> Int {
        let pending = PendingShares.drain()
        guard !pending.isEmpty else { return 0 }
        let have = Set(((try? context.fetch(FetchDescriptor<SavedItem>())) ?? []).map(\.urlString))
        var added = 0
        for p in pending where !have.contains(p.urlString) {
            let title = p.title.isEmpty ? SavedLink.defaultTitle(for: p.urlString) : p.title
            context.insert(SavedItem(urlString: p.urlString, title: title, category: SavedLink.defaultCategory(for: p.urlString)))
            added += 1
        }
        try? context.save()
        return added
    }
}

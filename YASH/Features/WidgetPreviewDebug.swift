#if DEBUG
import SwiftUI
import WidgetKit

/// DEBUG only: shows the widget views on screen so they can be checked without adding them to a home screen.
struct WidgetPreviewDebug: View {
    var body: some View {
        let day: WidgetSnapshot = { var s = WidgetSnapshot.sample; s.lastOpened = Date(); return s }()
        let nudge: WidgetSnapshot = { var s = WidgetSnapshot.sample; s.lastOpened = nil; return s }()
        ScrollView {
            VStack(spacing: 18) {
                row(day, .systemSmall); row(nudge, .systemSmall)
                row(day, .systemMedium); row(nudge, .systemMedium)
            }.padding(20)
        }
        .background(Color(white: 0.1))
    }
    private func row(_ snap: WidgetSnapshot, _ f: WidgetFamily) -> some View {
        let size = f == .systemSmall ? CGSize(width: 158, height: 158) : CGSize(width: 338, height: 158)
        return YASHWidgetView(entry: Entry(date: Date(), snap: snap), familyOverride: f)
            .padding(16).frame(width: size.width, height: size.height)
            .background(Background(strong: snap.lastOpened == nil))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
#endif

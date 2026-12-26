import WidgetKit
import SwiftUI

struct YASHWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YASHWidget", provider: Provider()) { YASHWidgetView(entry: $0) }
            .configurationDisplayName("YASH today")
            .description("Reminds you to open YASH, then shows what to do right now and your progress.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct YASHWidgetBundle: WidgetBundle {
    var body: some Widget { YASHWidget() }
}

#Preview("Day small", as: .systemSmall) { YASHWidget() } timeline: {
    Entry(date: Date(), snap: { var s = WidgetSnapshot.sample; s.lastOpened = Date(); return s }())
}
#Preview("Nudge medium", as: .systemMedium) { YASHWidget() } timeline: {
    Entry(date: Date(), snap: { var s = WidgetSnapshot.sample; s.lastOpened = nil; return s }())
}

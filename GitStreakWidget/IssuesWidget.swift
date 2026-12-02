import SwiftUI
import WidgetKit
import GitStreakKit

struct IssuesWidget: Widget {
    let kind: String = "IssuesWidget"

    var body: some WidgetConfiguration {
        // Edit Widget offers "When Clicked": open the issues on GitHub (default) or open GitStreak.
        AppIntentConfiguration(kind: kind, intent: IssuesWidgetIntent.self, provider: IssuesTimelineProvider()) { entry in
            IssuesSmallWidgetView(entry: entry.base, clickAction: entry.clickAction)  // sets its own widgetURL
        }
        .configurationDisplayName("Issues")
        .description("Shows an overview of your created, assigned, or mentioned issues on GitHub.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
        .containerBackgroundRemovable(false)
    }
}

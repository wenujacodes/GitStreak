import AppIntents
import WidgetKit
import GitStreakKit

/// The "When Clicked" choice in the Issues widget's Edit Widget panel.
enum IssuesClickOption: String, AppEnum {
    case openGitHub
    case openApp

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Click Action" }

    static var caseDisplayRepresentations: [IssuesClickOption: DisplayRepresentation] {
        [
            .openGitHub: "Open on GitHub",
            .openApp: "Open GitStreak",
        ]
    }

    var action: IssuesWidgetClickAction {
        switch self {
        case .openGitHub: return .openGitHub
        case .openApp: return .openApp
        }
    }
}

/// Settings for one Issues widget (right-click → Edit Widget).
struct IssuesWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Issues" }
    static var description: IntentDescription { "Choose what happens when you click the widget." }

    @Parameter(title: "When Clicked", default: .openGitHub)
    var clickAction: IssuesClickOption

    init() {}
}

struct IssuesEntry: TimelineEntry {
    let base: GitStreakEntry
    let clickAction: IssuesWidgetClickAction

    var date: Date { base.date }
}

/// Same cached data as the other widgets, plus this widget's click setting.
struct IssuesTimelineProvider: AppIntentTimelineProvider {
    private let base = GitStreakTimelineProvider()

    func placeholder(in context: Context) -> IssuesEntry {
        IssuesEntry(base: .placeholder, clickAction: .openGitHub)
    }

    func snapshot(for configuration: IssuesWidgetIntent, in context: Context) async -> IssuesEntry {
        IssuesEntry(base: base.snapshotEntry(), clickAction: configuration.clickAction.action)
    }

    func timeline(for configuration: IssuesWidgetIntent, in context: Context) async -> Timeline<IssuesEntry> {
        let entry = IssuesEntry(base: base.createEntry(), clickAction: configuration.clickAction.action)
        return Timeline(entries: [entry], policy: .after(GitStreakTimelineProvider.nextUpdate()))
    }
}

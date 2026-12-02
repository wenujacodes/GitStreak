import SwiftUI
import WidgetKit
import GitStreakKit

public struct IssuesSmallWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    var entry: GitStreakEntry

    private var widgetGradient: LinearGradient {
        LinearGradient(
            colors: colorScheme == .dark
                ? [Color(hex: "#242426"), Color(hex: "#141416")]
                : [Color.white, Color.white],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var clickAction: IssuesWidgetClickAction

    public init(entry: GitStreakEntry, clickAction: IssuesWidgetClickAction = .openGitHub) {
        self.entry = entry
        self.clickAction = clickAction
    }

    private var activeFilter: IssueWidgetFilter {
        if let raw = UserDefaults(suiteName: "group.com.gitstreak")?.string(forKey: "issueWidgetFilter"),
           let filter = IssueWidgetFilter(rawValue: raw) {
            return filter
        }
        return UserPreferences.shared.issueWidgetFilter
    }

    /// Per the widget's "When Clicked" setting: these issues on github.com, or the app.
    /// Without data (signed out, not synced) a click always opens the app.
    private var clickURL: URL {
        var hasData = false
        if case .loaded = entry.state, entry.contributionData != nil { hasData = true }
        return clickAction.link(filter: activeFilter, hasData: hasData).url
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch entry.state {
            case .loaded:
                if let data = entry.contributionData {
                    let filter = activeFilter
                    let count = data.activityStats.count(for: filter)
                    let labelText = filter.shortLabel

                    VStack(alignment: .leading, spacing: 0) {
                        IssueIconView()
                            .frame(width: 20, height: 20)
                            .foregroundColor(.primary)

                        Spacer()

                        Text("\(count)")
                            .font(.system(size: 42, weight: .bold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        Text(labelText)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    .padding(14)
                } else {
                    EmptyView()
                }
            case .noUser:
                VStack(spacing: 8) {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary)
                    Text("Add GitHub Account")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .noData:
                VStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary)
                    Text("Open app to sync")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .error(let msg):
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 24))
                        .foregroundColor(.orange)
                    Text(msg)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(clickURL)
        .background(widgetGradient)
        .containerBackground(for: .widget) {
            widgetGradient
        }
    }
}

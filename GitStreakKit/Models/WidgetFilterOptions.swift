import Foundation

public enum PRWidgetFilter: String, Codable, CaseIterable, Sendable {
    case allCreated = "all_created"
    case openCreated = "open_created"
    case created = "created"
    case assigned = "assigned"
    case mentioned = "mentioned"
    case reviewRequested = "review_requested"

    public var displayName: String {
        switch self {
        case .allCreated, .created: return "All Authored by You"
        case .openCreated: return "Currently Open Authored by You"
        case .assigned: return "Assigned to You"
        case .mentioned: return "Involves You"
        case .reviewRequested: return "Review Requested"
        }
    }

    public var shortLabel: String {
        switch self {
        case .allCreated, .created: return "All PRs"
        case .openCreated: return "Open PRs"
        case .assigned: return "Assigned PRs"
        case .mentioned: return "Involved PRs"
        case .reviewRequested: return "Review Requests"
        }
    }

    public static var selectableCases: [PRWidgetFilter] {
        [.allCreated, .openCreated, .assigned, .mentioned, .reviewRequested]
    }
}

public enum IssueWidgetFilter: String, Codable, CaseIterable, Sendable {
    case allCreated = "all_created"
    case openCreated = "open_created"
    case assigned = "assigned"

    public var displayName: String {
        switch self {
        case .allCreated: return "All Opened by You"
        case .openCreated: return "Currently Open by You"
        case .assigned: return "Assigned to You"
        }
    }

    public var shortLabel: String {
        switch self {
        case .allCreated: return "All Issues"
        case .openCreated: return "Open Issues"
        case .assigned: return "Assigned Issues"
        }
    }

    /// The GitHub search the widget counts. The same query opens on github.com,
    /// so the page lists exactly the issues behind the number.
    public func searchQuery(username: String) -> String {
        switch self {
        case .allCreated: return "type:issue author:\(username)"
        case .openCreated: return "type:issue author:\(username) is:open"
        case .assigned: return "type:issue assignee:\(username) is:open"
        }
    }

    /// github.com search results for `searchQuery`. Works signed out too (public issues).
    public func searchURL(username: String) -> URL {
        var components = URLComponents(string: "https://github.com/search")!
        components.queryItems = [
            URLQueryItem(name: "q", value: searchQuery(username: username)),
            URLQueryItem(name: "type", value: "issues"),
        ]
        return components.url!
    }
}

/// What clicking the Issues widget does. Chosen per widget with Edit Widget.
public enum IssuesWidgetClickAction: String, CaseIterable, Sendable {
    /// Open the issues behind the number on github.com, in the default browser.
    case openGitHub = "open_github"
    /// Open the GitStreak window.
    case openApp = "open_app"

    /// Without data yet (signed out, not synced) every click opens the app.
    public func link(filter: IssueWidgetFilter, hasData: Bool) -> AppLink {
        guard hasData, self == .openGitHub else { return .openApp }
        return .issues(filter)
    }
}

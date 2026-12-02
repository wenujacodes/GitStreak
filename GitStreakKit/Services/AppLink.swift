import Foundation

/// The URLs widgets open when clicked. The app handles them (`AppDelegate`).
///
/// Without a URL, a widget click on macOS may only activate an app that runs in the
/// background, leaving its Dock icon showing but no window.
public enum AppLink: Equatable, Sendable {
    /// Show the main window: `gitstreak://open`.
    case openApp
    /// Open the GitHub issues the Issues widget counts, in the default browser:
    /// `gitstreak://issues?filter=assigned`.
    case issues(IssueWidgetFilter)

    /// Registered under `CFBundleURLTypes` in `project.yml`.
    public static let scheme = "gitstreak"

    /// Kept for widgets that only open the app.
    public static let open = AppLink.openApp.url

    public var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        switch self {
        case .openApp:
            components.host = "open"
        case .issues(let filter):
            components.host = "issues"
            components.queryItems = [URLQueryItem(name: "filter", value: filter.rawValue)]
        }
        return components.url!
    }

    /// Reads a clicked URL. Any other `gitstreak://` URL (an unknown filter, a link from
    /// a newer widget) falls back to opening the app.
    public init?(url: URL) {
        guard Self.isAppLink(url) else { return nil }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        if components?.host == "issues",
           let raw = components?.queryItems?.first(where: { $0.name == "filter" })?.value,
           let filter = IssueWidgetFilter(rawValue: raw) {
            self = .issues(filter)
        } else {
            self = .openApp
        }
    }

    /// True for any `gitstreak://` URL.
    public static func isAppLink(_ url: URL) -> Bool {
        url.scheme?.lowercased() == scheme
    }
}

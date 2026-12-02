import Foundation

/// The URL a widget opens when it is clicked, so the app knows to show its window.
///
/// Without a URL, a widget click on macOS may only activate an app that runs in the
/// background, leaving its Dock icon showing but no window.
public enum AppLink {
    /// Registered under `CFBundleURLTypes` in `project.yml`.
    public static let scheme = "gitstreak"

    /// Opens the main window.
    public static let open = URL(string: "\(scheme)://open")!

    /// True for any `gitstreak://` URL.
    public static func isAppLink(_ url: URL) -> Bool {
        url.scheme?.lowercased() == scheme
    }
}

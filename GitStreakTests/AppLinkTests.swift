import XCTest
@testable import GitStreakKit

final class AppLinkTests: XCTestCase {
    func testOpenURLUsesRegisteredScheme() {
        XCTAssertEqual(AppLink.open.absoluteString, "gitstreak://open")
        XCTAssertEqual(AppLink(url: AppLink.open), .openApp)
    }

    func testSchemeIsRegisteredInAppInfoPlist() throws {
        let types = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]])
        let schemes = types.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
        XCTAssertTrue(schemes.contains(AppLink.scheme), "Widgets open \(AppLink.open), so the app must register \(AppLink.scheme)://")
    }

    func testOnlyGitStreakURLsMatch() {
        XCTAssertTrue(AppLink.isAppLink(URL(string: "GITSTREAK://open")!))
        XCTAssertNil(AppLink(url: URL(string: "https://github.com")!))
        XCTAssertNil(AppLink(url: URL(fileURLWithPath: "/tmp/gitstreak")))
    }

    func testIssuesLinkRoundTripsEveryFilter() {
        for filter in IssueWidgetFilter.allCases {
            let link = AppLink.issues(filter)
            XCTAssertEqual(link.url.absoluteString, "gitstreak://issues?filter=\(filter.rawValue)")
            XCTAssertEqual(AppLink(url: link.url), link)
        }
    }

    /// A link the app doesn't understand (e.g. from a newer widget) still opens the app.
    func testUnknownLinksFallBackToOpeningTheApp() {
        XCTAssertEqual(AppLink(url: URL(string: "gitstreak://issues?filter=bogus")!), .openApp)
        XCTAssertEqual(AppLink(url: URL(string: "gitstreak://issues")!), .openApp)
        XCTAssertEqual(AppLink(url: URL(string: "gitstreak://somethingNew")!), .openApp)
    }

    func testIssueSearchURLs() {
        XCTAssertEqual(IssueWidgetFilter.allCreated.searchURL(username: "octocat").absoluteString,
                       "https://github.com/search?q=type:issue%20author:octocat&type=issues")
        XCTAssertEqual(IssueWidgetFilter.openCreated.searchURL(username: "octocat").absoluteString,
                       "https://github.com/search?q=type:issue%20author:octocat%20is:open&type=issues")
        XCTAssertEqual(IssueWidgetFilter.assigned.searchURL(username: "octocat").absoluteString,
                       "https://github.com/search?q=type:issue%20assignee:octocat%20is:open&type=issues")
    }

    /// The widget's number and the page it opens must come from the same search.
    func testGraphQLCountsTheSameSearchesTheLinksOpen() {
        let query = GitHubGraphQL.buildQuery(username: "octocat")
        XCTAssertTrue(query.contains(#"issuesAllCreated: search(query: "type:issue author:octocat", type: ISSUE)"#))
        XCTAssertTrue(query.contains(#"issuesOpen: search(query: "type:issue author:octocat is:open", type: ISSUE)"#))
        XCTAssertTrue(query.contains(#"issuesAssigned: search(query: "type:issue assignee:octocat is:open", type: ISSUE)"#))
    }

    func testIssuesWidgetClickAction() {
        XCTAssertEqual(IssuesWidgetClickAction.openGitHub.link(filter: .assigned, hasData: true), .issues(.assigned))
        XCTAssertEqual(IssuesWidgetClickAction.openApp.link(filter: .assigned, hasData: true), .openApp)
        // Without data there is nothing to show on GitHub yet: open the app to sign in or sync.
        XCTAssertEqual(IssuesWidgetClickAction.openGitHub.link(filter: .assigned, hasData: false), .openApp)
        XCTAssertEqual(IssuesWidgetClickAction.openApp.link(filter: .allCreated, hasData: false), .openApp)
    }
}

import XCTest
@testable import GitStreakKit

final class AppLinkTests: XCTestCase {
    func testOpenURLUsesRegisteredScheme() {
        XCTAssertEqual(AppLink.open.absoluteString, "gitstreak://open")
        XCTAssertTrue(AppLink.isAppLink(AppLink.open))
    }

    func testSchemeIsRegisteredInAppInfoPlist() throws {
        let types = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]])
        let schemes = types.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
        XCTAssertTrue(schemes.contains(AppLink.scheme), "Widgets open \(AppLink.open), so the app must register \(AppLink.scheme)://")
    }

    func testOnlyGitStreakURLsMatch() {
        XCTAssertTrue(AppLink.isAppLink(URL(string: "GITSTREAK://open")!))
        XCTAssertFalse(AppLink.isAppLink(URL(string: "https://github.com")!))
        XCTAssertFalse(AppLink.isAppLink(URL(fileURLWithPath: "/tmp/gitstreak")))
    }
}

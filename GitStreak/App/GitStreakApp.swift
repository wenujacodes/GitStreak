import SwiftUI
import AppKit
import GitStreakKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// True when launched at login or relaunched after a silent update: run without a window.
    private var launchedInBackground = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        let defaults = UserDefaults.standard
        let relaunchedAfterUpdate = defaults.bool(forKey: SparkleUpdaterViewModel.relaunchHiddenKey)
        defaults.removeObject(forKey: SparkleUpdaterViewModel.relaunchHiddenKey)

        // The launch event is only readable at this point.
        launchedInBackground = relaunchedAfterUpdate || BackgroundController.wasLaunchedAtLogin()
        if launchedInBackground && UserPreferences.shared.hasCompletedOnboarding {
            // Hide the Dock icon before it appears, not after.
            NSApp.setActivationPolicy(.accessory)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        StreakNotifier.shared.setUp()
        if UserPreferences.shared.hasCompletedOnboarding && StreakNotificationPreferences.load().enabled {
            Task { await StreakNotifier.shared.requestAuthorization() }
        }

        Task { @MainActor in
            SparkleUpdaterViewModel.shared.checkForUpdatesInBackground()
        }

        let background = BackgroundController.shared
        background.start()
        background.setUpLaunchAtLoginIfNeeded()
        if launchedInBackground && UserPreferences.shared.hasCompletedOnboarding {
            background.startHidden()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        StreakNotifier.shared.removeScheduledReminders()
    }

    /// The user opened GitStreak again while it was running in the background.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // If we showed a window ourselves, stop SwiftUI from opening a second one.
        return !BackgroundController.shared.showApp()
    }

    /// A widget was clicked (see `AppLink`).
    func application(_ application: NSApplication, open urls: [URL]) {
        for link in urls.compactMap(AppLink.init(url:)) {
            switch link {
            case .openApp:
                // Show the window, even when the app was running in the background without one.
                BackgroundController.shared.showApp()
            case .issues(let filter):
                // Open the issues the widget counts in the default browser; stay in the background.
                guard let username = UserPreferences.shared.username,
                      GitHubGraphQL.isValidUsername(username) else {
                    BackgroundController.shared.showApp()
                    continue
                }
                NSWorkspace.shared.open(filter.searchURL(username: username))
                BackgroundController.shared.hideDockIconIfNoWindows()
            }
        }
    }

    /// Keep running after the window closes so widgets stay fresh,
    /// unless onboarding isn't finished yet (nothing to refresh).
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return !UserPreferences.shared.hasCompletedOnboarding
    }
}

@main
struct GitStreakApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding: Bool = false

    var body: some Scene {
        WindowGroup(id: ContentView.windowID) {
            ContentView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        // Only gitstreak://open may open this window. Other links (Issues widget) never do.
        .handlesExternalEvents(matching: [AppLink.open.absoluteString])

        Settings {
            SettingsView()
        }
        .windowResizability(.contentSize)
        .commands {
            if !hasCompletedOnboarding {
                CommandGroup(replacing: .appSettings) { }
            }
            // GitStreak has one main window: remove File > New Window (Cmd+N).
            CommandGroup(replacing: .newItem) { }
            CommandGroup(replacing: .appInfo) {
                Button("About GitStreak") {
                    showAboutPanel()
                }
            }
            CommandGroup(after: .appInfo) {
                Button("Check for Updates...") {
                    SparkleUpdaterViewModel.shared.checkForUpdates()
                }
            }
        }
    }

    @MainActor
    private func showAboutPanel() {
        NSApplication.shared.orderFrontStandardAboutPanel(options: [
            .applicationName: "GitStreak",
            NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): "Copyright © 2026 Wenuja Liyanamana. All rights reserved."
        ])
    }
}

struct ContentView: View {
    static let windowID = "main"

    @Environment(\.openWindow) private var openWindow
    @State private var hasCompletedOnboarding = UserPreferences.shared.hasCompletedOnboarding

    var body: some View {
        ZStack {
            if hasCompletedOnboarding {
                DashboardView()
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else {
                OnboardingView(onComplete: {
                    withAnimation(.easeInOut(duration: 0.45)) {
                        UserPreferences.shared.hasCompletedOnboarding = true
                        hasCompletedOnboarding = true
                    }
                    if StreakNotificationPreferences.load().enabled {
                        Task { await StreakNotifier.shared.requestAuthorization() }
                    }
                })
                .transition(.opacity.combined(with: .scale(scale: 1.02)))
            }
        }
        .animation(.easeInOut(duration: 0.45), value: hasCompletedOnboarding)
        // A widget click (gitstreak://open) goes to this window if it exists, instead of
        // SwiftUI opening a new window for every click. With no window, SwiftUI opens one.
        .handlesExternalEvents(preferring: [AppLink.open.absoluteString], allowing: [AppLink.open.absoluteString])
        .onAppear {
            // Lets the app delegate open a window again after this one was closed.
            let openWindow = openWindow
            BackgroundController.shared.openMainWindow = { openWindow(id: ContentView.windowID) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .userPreferencesDidChange)) { _ in
            withAnimation(.easeInOut(duration: 0.45)) {
                self.hasCompletedOnboarding = UserPreferences.shared.hasCompletedOnboarding
            }
        }
    }
}

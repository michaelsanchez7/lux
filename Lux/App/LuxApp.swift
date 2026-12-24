// Lux
// Designed and programmed by Michael Sanchez

import SwiftUI

@main
struct LuxApp: App {
    /// Set to true and the first launch after every install starts from the
    /// onboarding, even if the home was set up before.
    private static let onboardsEachInstall = false
    #if DEBUG
    /// Set to true and every launch from Xcode does.
    private static let alwaysOnboards = false
    #endif

    init() {
        let settings = UserDefaults.standard
        // The app is put in a new folder each time it's installed.
        let install = Bundle.main.bundleURL.deletingLastPathComponent().lastPathComponent
        if settings.string(forKey: "install") != install {
            settings.set(install, forKey: "install")
            if Self.onboardsEachInstall { settings.set(false, forKey: "hasSetUpHome") }
        }
        #if DEBUG
        if Self.alwaysOnboards { settings.set(false, forKey: "hasSetUpHome") }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

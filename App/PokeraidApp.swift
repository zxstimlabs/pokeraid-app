import SwiftUI

@main
struct PokeraidApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

struct RootView: View {
    @AppStorage(AppAppearance.key) private var appearance = AppAppearance.system

    var body: some View {
        HomeView()
            .tint(Theme.accent)
            // Settings › Appearance. Theme's colors follow it.
            .appAppearance(appearance)
            // `Text` formats numbers by this locale: the English way, like 1,450, not by the iPhone's region.
            .environment(\.locale, .english)
    }
}

extension Locale {
    /// English conventions for numbers, like commas between thousands. The app is in English, so its numbers are too,
    /// whatever the iPhone's region.
    static let english = Locale(identifier: "en_US")
}

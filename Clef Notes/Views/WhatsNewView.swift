import SwiftUI

/// What changed in the newest release, shown once to people updating from an earlier one.
/// New users see onboarding instead, which covers the same things.
struct WhatsNewView: View {
    /// The release this screen describes. Change it along with the text below. Small fixes that
    /// aren't worth a screen leave it alone, so it isn't the app's own version number.
    static let release = "1.5"
    static let lastSeenKey = "whatsNew.lastSeen"

    /// Saves nothing. For the Debug section of Settings.
    var isPreview = false
    let onFinish: () -> Void

    var body: some View {
        OnboardingPage(
            title: "What's New",
            message: "Meet the Neighbors! Every student gets a building full of music lovers who dance along to practice and leave friendly notes.",
            primaryTitle: "Show The Neighbors",
            primaryAction: { finish(showsNeighbors: true) },
            secondaryTitle: "No Thanks",
            secondaryAction: { finish(showsNeighbors: false) }
        ) {
            NeighborsPreview(instrument: .violin, pageFraction: 0.36)
            OnboardingFootnote("You can change this any time in Settings.")
            VStack(alignment: .leading, spacing: 22) {
                FeatureLine(icon: "gamecontroller", title: "New Games",
                            detail: "Sing with the Mouse Choir, train your ear and learn to read notes.")
                FeatureLine(icon: "waveform", title: "Better Recordings",
                            detail: "Starting the metronome no longer cuts a recording short.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
        }
    }

    private func finish(showsNeighbors: Bool) {
        if !isPreview {
            UserDefaults.standard.set(showsNeighbors, forKey: NeighborsManager.showsCardKey)
        }
        onFinish()
    }
}

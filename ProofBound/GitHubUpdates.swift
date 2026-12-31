#if GITHUB_UPDATES
import Sparkle
import SwiftUI

@MainActor
final class GitHubUpdates {
    let controller = SPUStandardUpdaterController(
        startingUpdater: true,
        updaterDelegate: nil,
        userDriverDelegate: nil
    )
}

struct CheckForUpdatesCommands: Commands {
    let updater: SPUUpdater
    @State private var canCheckForUpdates = false

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Check for Updates…") { updater.checkForUpdates() }
                .disabled(!canCheckForUpdates)
                .onReceive(updater.publisher(for: \.canCheckForUpdates)) {
                    canCheckForUpdates = $0
                }
        }
    }
}

struct GitHubUpdateSettings: View {
    let updater: SPUUpdater
    @State private var automaticallyChecks = false
    @State private var automaticallyInstalls = false

    var body: some View {
        Form {
            Toggle("Automatically check for updates", isOn: $automaticallyChecks)
                .onChange(of: automaticallyChecks) { _, enabled in
                    if updater.automaticallyChecksForUpdates != enabled {
                        updater.automaticallyChecksForUpdates = enabled
                    }
                }
            Toggle("Automatically install updates", isOn: $automaticallyInstalls)
                .disabled(!automaticallyChecks)
                .onChange(of: automaticallyInstalls) { _, enabled in
                    if updater.automaticallyDownloadsUpdates != enabled {
                        updater.automaticallyDownloadsUpdates = enabled
                    }
                }
        }
        .padding()
        .frame(width: 380)
        .onReceive(updater.publisher(for: \.automaticallyChecksForUpdates)) {
            automaticallyChecks = $0
        }
        .onReceive(updater.publisher(for: \.automaticallyDownloadsUpdates)) {
            automaticallyInstalls = $0
        }
    }
}
#endif

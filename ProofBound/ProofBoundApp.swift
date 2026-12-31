import SwiftUI

@main
struct ProofBoundApp: App {
    @StateObject private var model = SearchModel()
    @StateObject private var saved = SavedWorkStore()

    #if GITHUB_UPDATES
    private let updates = GitHubUpdates()
    #endif

    var body: some Scene {
        WindowGroup("MathProofBound") {
            WorkspaceView(model: model, saved: saved)
                .frame(minWidth: 850, minHeight: 600)
                .modifier(WelcomePresenter())
                .task {
                    if model.result == nil { model.run() }
                }
        }
        .defaultSize(width: 1110, height: 740)
        .handlesExternalEvents(matching: [])
        .commands {
            #if GITHUB_UPDATES
            CheckForUpdatesCommands(updater: updates.controller.updater)
            #endif
            HelpCommands()
            ExploreCommands()
            CommandMenu("Search") {
                Button("Run Search") { model.run() }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                    .disabled(model.inProgress)
            }
        }

        Window("MathProofBound Help", id: HelpView.windowID) {
            HelpView()
        }
        .defaultSize(width: 720, height: 680)
        .windowResizability(.contentMinSize)

        Window("First Search Walkthrough", id: FirstSearchWalkthrough.windowID) {
            FirstSearchWalkthrough()
        }
        .defaultSize(width: 630, height: 540)
        .windowResizability(.contentMinSize)

        Window("Challenges", id: ChallengesView.windowID) {
            ChallengesView()
        }
        .defaultSize(width: 940, height: 700)
        // Challenge files open here, not in the main window.
        .handlesExternalEvents(matching: [SharedChallenge.fileExtension])
        .windowResizability(.contentMinSize)

        WindowGroup("Curve of a Solution", id: SolutionCurveView.windowID, for: Triple.self) { $triple in
            SolutionCurveView(triple: triple)
        } defaultValue: {
            SolutionCurveView.example
        }
        .defaultSize(width: 960, height: 760)
        .handlesExternalEvents(matching: [])
        .commandsRemoved()

        Window("Math Bridge", id: MathBridgeView.windowID) {
            MathBridgeView()
        }
        .defaultSize(width: 1050, height: 730)
        .windowResizability(.contentMinSize)

        Window("Curve and Wave Match", id: CurveWaveMatchView.windowID) {
            CurveWaveMatchView()
        }
        .defaultSize(width: 1050, height: 760)
        .windowResizability(.contentMinSize)
        #if GITHUB_UPDATES
        Settings {
            GitHubUpdateSettings(updater: updates.controller.updater)
        }
        #endif
    }
}


private struct ExploreCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandMenu("Explore") {
            Button("Open Challenges") { openWindow(id: ChallengesView.windowID) }
            Divider()
            Button("Open Curve of a Solution") {
                openWindow(id: SolutionCurveView.windowID, value: SolutionCurveView.example)
            }
            Button("Open Math Bridge") { openWindow(id: MathBridgeView.windowID) }
            Button("Open Curve and Wave Match") { openWindow(id: CurveWaveMatchView.windowID) }
        }
    }
}

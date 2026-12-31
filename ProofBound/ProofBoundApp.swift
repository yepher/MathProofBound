import SwiftUI

@main
struct ProofBoundApp: App {
    @StateObject private var model = SearchModel()
    @StateObject private var saved = SavedWorkStore()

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
        .commands {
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
        .windowResizability(.contentMinSize)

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
    }
}


private struct ExploreCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandMenu("Explore") {
            Button("Open Challenges") { openWindow(id: ChallengesView.windowID) }
            Divider()
            Button("Open Math Bridge") { openWindow(id: MathBridgeView.windowID) }
            Button("Open Curve and Wave Match") { openWindow(id: CurveWaveMatchView.windowID) }
        }
    }
}

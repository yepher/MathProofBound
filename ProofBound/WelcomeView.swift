import SwiftUI

/// Shows the welcome screen the first time the app opens, and again from the Help menu.
struct WelcomePresenter: ViewModifier {
    static let pendingKey = "welcome-pending"

    @AppStorage(Self.pendingKey) private var pending = true
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.sheet(isPresented: $pending) {
            WelcomeView { choice in
                pending = false
                if let windowID = choice.windowID { openWindow(id: windowID) }
            }
        }
    }
}

struct WelcomeView: View {
    enum Choice: CaseIterable, Identifiable {
        case walkthrough, challenges, search

        var id: Self { self }

        /// Nil for the main window, which is already open behind the welcome screen.
        var windowID: String? {
            switch self {
            case .walkthrough: FirstSearchWalkthrough.windowID
            case .challenges: ChallengesView.windowID
            case .search: nil
            }
        }

        var title: String {
            switch self {
            case .walkthrough: "Walk me through it"
            case .challenges: "Try a challenge"
            case .search: "Explore on my own"
            }
        }

        var detail: String {
            switch self {
            case .walkthrough: "New here? Run your first search in three short steps."
            case .challenges: "Ten puzzles. Predict, search, then decide whether you can stop."
            case .search: "Go to the main window and choose your own primes."
            }
        }

        var icon: String {
            switch self {
            case .walkthrough: "play.circle"
            case .challenges: "flag.checkered"
            case .search: "magnifyingglass"
            }
        }
    }

    let choose: (Choice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Welcome to MathProofBound")
                    .font(.system(size: 25, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                paragraph("Pick a few prime numbers. The app finds the sums you can make from numbers built only from those primes, up to a limit you choose.")
            }

            HStack(alignment: .center, spacing: 14) {
                Text("5 + 27 = 32")
                    .font(.system(size: 27, weight: .medium, design: .serif))
                    .foregroundStyle(Palette.onEquation)
                    .fixedSize()
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(Palette.equation, in: RoundedRectangle(cornerRadius: 8))
                paragraph("This one uses only 2, 3, and 5, because 27 is 3 × 3 × 3 and 32 is 2 × 2 × 2 × 2 × 2.")
            }

            Text("The real question is when you can stop looking.")
                .font(.system(size: 15, weight: .semibold))

            VStack(spacing: 8) {
                ForEach(Choice.allCases) { row($0) }
            }

            Text("For a different topic, open Explore → Curve and Wave Match. To see this screen again, choose Help → Welcome.")
                .font(.system(size: 12))
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(24)
        .frame(width: 520)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
    }

    private func row(_ choice: Choice) -> some View {
        let suggested = choice == .walkthrough
        return Button { choose(choice) } label: {
            HStack(spacing: 13) {
                Image(systemName: choice.icon)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(suggested ? Palette.onAction : Palette.accent)
                    .frame(width: 26)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(choice.title).font(.system(size: 15, weight: .semibold))
                    Text(choice.detail)
                        .font(.system(size: 13))
                        .foregroundStyle(suggested ? Palette.onAction : Palette.muted)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(suggested ? Palette.onAction : Palette.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(suggested ? Palette.action : Palette.panel, in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                if !suggested { RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.line) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(choice == .walkthrough ? .defaultAction : choice == .search ? .cancelAction : nil)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundStyle(Palette.muted)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}

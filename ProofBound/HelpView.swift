import SwiftUI

struct HelpCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    @AppStorage(WelcomePresenter.pendingKey) private var welcomePending = true

    var body: some Commands {
        CommandGroup(replacing: .help) {
            Button("Welcome") { welcomePending = true }

            Button("MathProofBound Help") {
                openWindow(id: HelpView.windowID)
            }
            .keyboardShortcut("?", modifiers: .command)

            Button("Walk Me Through It") {
                openWindow(id: FirstSearchWalkthrough.windowID)
            }
        }
    }
}

struct HelpView: View {
    static let windowID = "math-proof-bound-help"
    @Environment(\.openWindow) private var openWindow

    private enum Topic: Hashable {
        case overview
        case example
    }

    var body: some View {
        ScrollViewReader { reader in
            VStack(alignment: .leading, spacing: 0) {
                header(reader)
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 21) {
                        overview.id(Topic.overview)
                        firstExample.id(Topic.example)
                    }
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 21)
                }
            }
        }
        .frame(minWidth: 560, minHeight: 460)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
    }

    private func header(_ reader: ScrollViewProxy) -> some View {
        HStack(spacing: 11) {
            Label("MathProofBound Help", systemImage: "book")
                .font(.system(size: 17, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Overview") { reader.scrollTo(Topic.overview, anchor: .top) }
            Button("First example") { reader.scrollTo(Topic.example, anchor: .top) }
                .buttonStyle(PrimaryButtonStyle())
        }
        .controlSize(.small)
        .padding(.horizontal, 24)
        .padding(.vertical, 13)
        .background(Palette.panel)
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("What the app does")
                .font(.system(size: 25, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            paragraph("Choose some allowed primes. MathProofBound finds sums a + b = c where every prime divisor of all three numbers comes from your list. It checks that a and b share no prime factor, and shows each sum once with a ≤ b.")

            Divider()

            topic("Why use it?", text: "Explore which sums are possible when you restrict the primes, compare two search limits, and see exactly what the search establishes. When the app has a stopping rule for your prime set, it can also determine when the list is complete at every size. You can export the results and their evidence for someone else to check.")

            topic("Who it’s for", text: "Students learning prime factorization or number theory, teachers demonstrating why a finite search needs a stopping point, and math explorers who want reproducible results.")
        }
        .padding(18)
        .modifier(Panel())
    }

    private var firstExample: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("First example: primes 2, 3, and 5")
                .font(.system(size: 25, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            paragraph("Open Examples → Classic example. The allowed primes are 2, 3, and 5, and Maximum c is 128. This asks for every positive coprime sum supported by those primes with a total no greater than 128.")

            Button {
                openWindow(id: FirstSearchWalkthrough.windowID)
            } label: {
                Label("Walk me through it", systemImage: "play.circle")
            }
            .buttonStyle(.bordered)

            step(1, "Check why a row qualifies",
                 text: "Select 5 + 27 = 32. The three numbers factor as 5, 3³, and 2⁵, so every prime used is allowed. The two addends share no prime factor: their greatest common divisor is 1. The app would skip 1 + 12 = 13 because 13 introduces a prime outside the list.")

            step(2, "See what the search checked",
                 text: "The app builds all 38 numbers up to 128 using only the allowed primes, including 1, which has no prime factors. It checks pairs of those numbers and keeps the sums that also use only the allowed primes and pass the coprimality check. There are 17 matching triples.")

            step(3, "Compare 127 with 128",
                 text: "Select Compare cutoffs and use 127 as the other cutoff. Up to 127, the app finds 16 solutions and can vouch for that range. At 128, 3 + 125 = 128 appears as the seventeenth solution.")

            step(4, "Read the stopping rule",
                 text: "A published classification for these three primes establishes that every qualifying sum has c ≤ 128. The app reaches that cutoff and independently finds the same count and largest total, so Search coverage says All solutions verified. That status applies to this prime set. For other sets, the app shows the range it has checked unless it has a stopping rule for them.")

            step(5, "Know when completeness is conditional",
                 text: "Try Examples → Conditional cutoff. The app has no proven stopping rule for 2, 3, and 7. If c < rad(abc)² always holds, every solution lies below (2 × 3 × 7)² = 1,764. That bound is unproven, so the app labels the list conditional and never calls it verified. Here rad(abc) means the product of the distinct primes dividing a, b, and c.")

            step(6, "Hunt for high quality",
                 text: "Quality compares c with rad(abc): it is log c divided by log rad(abc). Above 1, c is larger than the product of the primes that made it, which is unusual. Click the Quality column to sort, or switch to Chart. In the classic example, 3 + 125 = 128 scores 1.427, because rad(abc) is only 2 × 3 × 5 = 30.")

            step(7, "Let someone else check it",
                 text: "Choose Export → Lean proof to save a file for Lean, a program that checks mathematical proofs line by line. If Lean accepts the file, the list is right even if this app has bugs. Results that depend on a published list or an unproven bound say so in the file, as a named assumption.")

            Divider()

            topic("Check your own sum", text: "Click Check my sum under the search boxes and type two numbers. The app says whether their sum belongs in the search. If not, it names every rule the sum breaks. For example, 6 + 10 = 16 fails because 6 and 10 can both be divided by 2.")

            topic("Test yourself", text: "Open Challenges from the main window. In each one you make a prediction, run the search, then decide whether you can stop looking. There are ten, and your best scores are kept on this Mac.")
            topic("Share a challenge", text: "In Challenges, click New to write your own. Choose the primes and the largest total, and the app works out how many sums there are and whether the search can stop. Click Share to save a file for your students, who open it with a double-click. When they finish, Hand in answers saves their answers as a text file they can send back.")

            topic("See a curve break", text: "Open Explore → Math Bridge and click See it break at 23. At a few exceptional primes a curve crosses itself or comes to a sharp point. The app shows which one happens and the number the curve still leaves behind: 1, −1, or 0.")

            topic("Turn a solution into a curve", text: "Select a solution and click See its curve. The curve breaks at exactly the odd primes that divide a, b, or c. The window shows each break, counts the points at other primes, and explains the link to Fermat’s Last Theorem. The app also builds the curve’s own wave from those counts and checks it with a mirror test. Turn on Change one number to see the test fail. For a sum that matches a built-in wave, try 1 + 15 = 16 with primes 2, 3, and 5.")

            topic("See a curve match a wave", text: "Open Explore → Open Curve and Wave Match. The app counts points on a curve at each prime, then separately multiplies out the formula of a wave, known as a modular form. For the right pair, the two lists agree at every prime checked. Choose a different wave to see the match fall apart.")

            if let bound = StoppingBound.matching(primes: [2, 3, 5]),
               case .published(let table) = bound.source,
               let url = URL(string: table) {
                Link("View the published classification for 2, 3, and 5", destination: url)
                    .font(.system(size: 13, weight: .medium))
            }
        }
        .padding(18)
        .modifier(Panel())
    }

    private func topic(_ title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            paragraph(text)
        }
    }

    private func step(_ number: Int, _ title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number.formatted())
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(Palette.accent)
                .frame(width: 24, height: 24)
                .background(Palette.selection, in: Circle())
                .accessibilityLabel("Step \(number)")
            topic(title, text: text)
        }
        .padding(.vertical, 3)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundStyle(Palette.muted)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }
}

import SwiftUI

struct FirstSearchWalkthrough: View {
    static let windowID = "math-proof-bound-first-search"
    @StateObject private var demo = FirstSearchDemo()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Walk me through it")
                        .font(.system(size: 28, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Find a sum, raise the cutoff, then learn when you can stop.")
                        .foregroundStyle(Palette.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 9) {
                    phaseLabel("1. Set the rules", current: demo.step == 1)
                    phaseLabel("2. Search to 127", current: demo.step == 2)
                    phaseLabel("3. Raise to 128", current: demo.step == 3)
                }
                .accessibilityElement(children: .contain)

                VStack(alignment: .leading, spacing: 13) {
                    content
                    if let issue = demo.issue {
                        Label(issue, systemImage: "exclamationmark.circle")
                            .foregroundStyle(Palette.warning)
                    }
                }
                .padding(18)
                .modifier(Panel())
            }
            .padding(22)
        }
        .frame(minWidth: 490, minHeight: 390)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
    }

    private func phaseLabel(_ title: String, current: Bool) -> some View {
        Text(title)
            .font(.system(size: 12, weight: current ? .semibold : .regular))
            .foregroundStyle(current ? Palette.accent : Palette.muted)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(current ? Palette.equation : Palette.panel, in: Capsule())
            .accessibilityAddTraits(current ? .isSelected : [])
    }

    @ViewBuilder
    private var content: some View {
        switch demo.phase {
        case .setup:
            title("Use only primes 2, 3, and 5")
            paragraph("Every number in a sum must be made from these primes. The two addends must share no prime factor.")
            equation("5 + 27 = 32")
            paragraph("This sum works: 5 is allowed, 27 is 3³, and 32 is 2⁵. The addends share no prime factor.")
            primary("Search through 127") { demo.searchFirstRange() }
        case .lower(let result):
            title(result.headline)
            paragraph("The search checked every allowed sum through 127. There may still be a qualifying sum with a larger total.")
            paragraph("Raise the cutoff by one to see what changes.")
            primary("Raise the cutoff to 128") { demo.raiseCutoff(from: result) }
        case .finished(let comparison):
            title(comparison.higher.headline)
            if let added = comparison.added.first {
                equation("\(added.a) + \(added.b) = \(added.c)")
                paragraph("This is the extra solution at 128. Since 125 is 5³ and 128 is 2⁷, the sum uses only the allowed primes.")
            }
            paragraph(comparison.higher.coverageExplanation)
            if let bound = comparison.higher.coverage.stoppingBound,
               case .published(let tableURL) = bound.source, let url = URL(string: tableURL) {
                Link("See the complete published list", destination: url)
                    .font(.system(size: 13, weight: .medium))
            }
            Button("Start again") { demo.phase = .setup }
        }
    }

    private func title(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 21, weight: .semibold))
            .accessibilityAddTraits(.isHeader)
    }

    private func paragraph(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 14))
            .foregroundStyle(Palette.muted)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func equation(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 30, weight: .medium, design: .serif))
            .foregroundStyle(Palette.accent)
            .padding(.horizontal, 13)
            .padding(.vertical, 5)
            .background(Palette.equation, in: RoundedRectangle(cornerRadius: 8))
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.borderedProminent)
            .tint(Palette.action)
            .keyboardShortcut(.defaultAction)
    }
}

@MainActor
private final class FirstSearchDemo: ObservableObject {
    enum Phase {
        case setup
        case lower(SearchResult)
        case finished(SearchComparison)
    }

    @Published var phase: Phase = .setup
    @Published private(set) var issue: String?

    var step: Int {
        switch phase {
        case .setup: 1
        case .lower: 2
        case .finished: 3
        }
    }

    // These fixed searches each check at most 38 candidate integers.
    func searchFirstRange() {
        update {
            .lower(try IntegerSearch.run(.init(primes: [2, 3, 5], cutoff: 127)))
        }
    }

    func raiseCutoff(from lower: SearchResult) {
        update {
            let higher = try IntegerSearch.run(.init(primes: lower.parameters.primes, cutoff: 128))
            return .finished(try SearchComparison(lower, higher))
        }
    }

    private func update(_ next: () throws -> Phase) {
        do {
            phase = try next()
            issue = nil
        } catch {
            issue = error.localizedDescription
        }
    }
}

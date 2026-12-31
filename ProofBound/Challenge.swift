import Foundation

/// What a completed search lets you conclude about larger totals.
enum StoppingVerdict: Int, CaseIterable, Sendable {
    case complete, conditional, open

    init(_ coverage: SearchCoverage) {
        switch coverage {
        case .complete: self = .complete
        case .conditional: self = .conditional
        case .bounded, .belowStoppingCutoff, .boundMismatch: self = .open
        }
    }

    var text: String {
        switch self {
        case .complete: "Yes. This is every solution."
        case .conditional: "Only if an unproven bound is true."
        case .open: "No. Larger solutions are not ruled out."
        }
    }
}

enum ChallengeOutcome: Sendable {
    case search(SearchResult)
    case match(CurveWaveComparison)
}

struct ChallengeQuestion: Sendable {
    /// Every kind except `reason` takes its correct answer from the computed outcome.
    enum Kind: Sendable {
        case solutionCount([Int])
        case bestSolution([Triple])
        case matchCount([Int])
        case verdict
        case reason([String], correct: Int)
    }

    let prompt: String
    let kind: Kind
    /// Nil when it is worded from the computed outcome.
    let explanation: String?

    var options: [String] {
        switch kind {
        case .solutionCount(let counts), .matchCount(let counts):
            counts.map { $0.formatted() }
        case .bestSolution(let triples):
            triples.map { "\($0.a.formatted()) + \($0.b.formatted()) = \($0.c.formatted())" }
        case .verdict:
            StoppingVerdict.allCases.map(\.text)
        case .reason(let options, _):
            options
        }
    }

    func explanation(for outcome: ChallengeOutcome) -> String {
        if let explanation { return explanation }
        guard case .search(let result) = outcome else { return "" }
        if case .verdict = kind { return result.stoppingReason }
        return "The app checked every pair of allowed numbers with a total up to \(result.parameters.cutoff.formatted())."
    }

    /// Nil if the options do not include the computed answer, or the outcome is the wrong kind.
    func correctOption(for outcome: ChallengeOutcome) -> Int? {
        switch (kind, outcome) {
        case (.solutionCount(let counts), .search(let result)):
            counts.firstIndex(of: result.solutions.count)
        case (.bestSolution(let triples), .search(let result)):
            result.best.flatMap { triples.firstIndex(of: $0.triple) }
        case (.matchCount(let counts), .match(let comparison)):
            counts.firstIndex(of: comparison.matchCount)
        case (.verdict, .search(let result)):
            StoppingVerdict(result.coverage).rawValue
        case (.reason(_, let correct), _):
            correct
        default:
            nil
        }
    }
}

struct Challenge: Identifiable, Sendable {
    enum Level: String, CaseIterable, Sendable {
        case start = "Start here"
        case stopping = "Can you stop?"
        case further = "Go further"
        /// Written or opened on this Mac.
        case added = "Added by you"
    }

    enum Task: Sendable {
        case search(primes: [Int], cutoff: Int)
        /// Levels of a curve and a wave in `CurveWavePair.all`.
        case match(curveLevel: Int, waveLevel: Int)
    }

    struct MissingPair: Error {}

    /// Saved with progress, so it must not change between versions.
    let id: String
    let title: String
    let level: Level
    let task: Task
    let introduction: String
    /// The first question is a prediction, asked before the app computes anything.
    let questions: [ChallengeQuestion]
    var author: String? = nil

    func run() throws -> ChallengeOutcome {
        switch task {
        case .search(let primes, let cutoff):
            return .search(try IntegerSearch.run(SearchParameters(primes: primes, cutoff: cutoff)))
        case .match(let curveLevel, let waveLevel):
            guard let curve = CurveWavePair.all.first(where: { $0.level == curveLevel }),
                  let wave = CurveWavePair.all.first(where: { $0.level == waveLevel }) else { throw MissingPair() }
            return .match(CurveWaveComparison(curve: curve, wave: wave))
        }
    }
}

extension SearchResult {
    /// Why the search can or can’t stop here, worded for students.
    var stoppingReason: String {
        switch coverage {
        case .complete where !parameters.primes.contains(2):
            "Every allowed number is odd, and two odd numbers add up to an even one. No sum is possible at any size."
        case .complete(let bound):
            if case .published = bound.source {
                "\(StoppingBound.authors) proved that no sum for these primes goes past \(bound.cutoff.formatted())."
            } else {
                "With so few allowed primes, a short argument rules out every total above \(bound.cutoff.formatted())."
            }
        case .conditional:
            "The app has no proven stopping point for these primes. It has a rule that would make this the full list, but nobody has proved that rule."
        case .belowStoppingCutoff(let bound) where bound.isConjectural:
            "The app has no proven stopping point for these primes. Even its unproven rule needs a search up to \(bound.cutoff.formatted())."
        case .belowStoppingCutoff(let bound):
            "The proven stopping point for these primes is \(bound.cutoff.formatted()), so this search ends too early."
        case .bounded:
            "The app has no stopping point for these primes, so it can only vouch for the range it searched."
        case .boundMismatch:
            "This result disagrees with the app’s stopping rule, so the app makes no claim beyond the range it searched."
        }
    }
}

extension Challenge {
    static let all: [Challenge] = [
        Challenge(
            id: "first-sums", title: "Your first sums", level: .start,
            task: .search(primes: [2, 3], cutoff: 9),
            introduction: "You may only use numbers built from 2 and 3, such as 1, 2, 3, 4, 6, 8, and 9. Two of them must add up to a third, and the two you add can’t share a prime factor.",
            questions: [
                .init(prompt: "How many sums are there with a total up to 9?",
                      kind: .solutionCount([1, 4, 9, 15]),
                      explanation: "They are 1 + 1 = 2, 1 + 2 = 3, 1 + 3 = 4, and 1 + 8 = 9. A sum like 2 + 4 = 6 doesn’t count, because 2 and 4 are both even."),
                .init(prompt: "Can you stop searching here?",
                      kind: .verdict,
                      explanation: "With only two allowed primes, a short argument rules out every total above 9."),
                .init(prompt: "Why must one of the added numbers be 1?",
                      kind: .reason([
                        "Every sum has to start from the smallest number.",
                        "No two of the three numbers can share a prime, and there are only two primes to go around.",
                        "The app only tries sums that start with 1.",
                      ], correct: 1),
                      explanation: "Three numbers bigger than 1 would each need a prime of their own. With two primes, one number has to go without, and the only number with no primes is 1."),
            ]),
        Challenge(
            id: "all-odd", title: "The odd club", level: .start,
            task: .search(primes: [3, 5, 7], cutoff: 1_000),
            introduction: "This time 2 is banned. You may use numbers built from 3, 5, and 7, such as 1, 9, 15, 21, and 35.",
            questions: [
                .init(prompt: "How many sums are there with a total up to 1,000?",
                      kind: .solutionCount([0, 3, 11, 42]),
                      explanation: "Not one. Try a few by hand: 1 + 3 = 4 and 5 + 7 = 12 both need a 2."),
                .init(prompt: "Can you stop searching here?",
                      kind: .verdict,
                      explanation: "You could have stopped before you started. No search is needed for this one."),
                .init(prompt: "What rules out every sum, however large?",
                      kind: .reason([
                        "3, 5, and 7 are too far apart.",
                        "A thousand is a big enough search to be sure.",
                        "Odd plus odd is always even, and every allowed number is odd.",
                      ], correct: 2),
                      explanation: "Without 2, every number you can build is odd. Two odd numbers add up to an even one, which you aren’t allowed to use."),
            ]),
        Challenge(
            id: "no-help", title: "A prime that doesn’t help", level: .start,
            task: .search(primes: [2, 23], cutoff: 1_000),
            introduction: "With only 2, the single possible sum is 1 + 1 = 2. Now you may also use 23.",
            questions: [
                .init(prompt: "How many sums are there with a total up to 1,000?",
                      kind: .solutionCount([1, 2, 5, 12]),
                      explanation: "Still just 1 + 1 = 2. Adding 23 bought you nothing."),
                .init(prompt: "Can you stop searching here?",
                      kind: .verdict,
                      explanation: "The two-prime argument covers this pair too."),
                .init(prompt: "Which of these primes would have given you a new sum with 2?",
                      kind: .reason([
                        "31, because 1 + 31 = 32 and 32 is a power of 2.",
                        "29, because it is larger than 23.",
                        "37, because 1 + 37 = 38 and 38 is even.",
                      ], correct: 0),
                      explanation: "Apart from 1 + 8 = 9, a prime only helps if it sits right next to a power of 2. For 23, the neighbors are 22 and 24, and neither is one."),
            ]),
        Challenge(
            id: "one-short", title: "One step short", level: .stopping,
            task: .search(primes: [2, 3, 5], cutoff: 127),
            introduction: "Use numbers built from 2, 3, and 5. The search stops at 127.",
            questions: [
                .init(prompt: "How many sums are there with a total up to 127?",
                      kind: .solutionCount([6, 16, 45, 127]),
                      explanation: "A third prime opens up more sums, such as 5 + 27 = 32 and 1 + 80 = 81."),
                .init(prompt: "Can you stop searching here?",
                      kind: .verdict,
                      explanation: "The proven stopping point for 2, 3, and 5 is 128, so this search ends one step too early."),
                .init(prompt: "Which sum did this search miss?",
                      kind: .reason([
                        "64 + 64 = 128",
                        "3 + 125 = 128",
                        "28 + 100 = 128",
                      ], correct: 1),
                      explanation: "125 is 5 × 5 × 5 and 128 is a power of 2. The others fail: 64 and 64 share a 2, and 28 needs a 7."),
            ]),
        Challenge(
            id: "keep-going", title: "Keep going anyway", level: .stopping,
            task: .search(primes: [2, 3, 5], cutoff: 1_000_000),
            introduction: "Same primes: 2, 3, and 5. Up to 128 there are 17 sums. This search goes all the way to a million.",
            questions: [
                .init(prompt: "How many sums are there with a total up to 1,000,000?",
                      kind: .solutionCount([17, 41, 170, 1_700]),
                      explanation: "Nothing new turns up after 3 + 125 = 128, however far you look."),
                .init(prompt: "Can you stop searching here?",
                      kind: .verdict,
                      explanation: "You could have stopped at 128."),
                .init(prompt: "What makes it safe to stop?",
                      kind: .reason([
                        "Nothing new appeared between 128 and a million.",
                        "Numbers built from 2, 3, and 5 run out before a million.",
                        "Mathematicians have proved that no sum for these primes goes past 128.",
                      ], correct: 2),
                      explanation: "A long quiet stretch is only a hint. The proof, by Rafael von Känel and Benjamin Matschke, is what settles it."),
            ]),
        Challenge(
            id: "big-if", title: "The big if", level: .stopping,
            task: .search(primes: [2, 3, 7], cutoff: 1_764),
            introduction: "Swap 5 for 7. The search goes to 1,764, which is (2 × 3 × 7)².",
            questions: [
                .init(prompt: "How many sums are there with a total up to 1,764?",
                      kind: .solutionCount([5, 13, 30, 88]),
                      explanation: "A few examples are 1 + 6 = 7, 1 + 48 = 49, and 1 + 63 = 64."),
                .init(prompt: "Can you stop searching here?",
                      kind: .verdict,
                      explanation: "The app has no proven stopping point for this set. It does have a rule that no known sum breaks, but nobody has proved that rule."),
                .init(prompt: "What would it take to turn this into a firm yes?",
                      kind: .reason([
                        "A proof that no larger sum exists.",
                        "Searching ten times further.",
                        "Checking the same range a second time.",
                      ], correct: 0),
                      explanation: "More searching can find a new sum, but it can never show that there are none left. Only a proof can do that."),
            ]),
        Challenge(
            id: "quiet", title: "Is a big search enough?", level: .stopping,
            task: .search(primes: [2, 3, 5, 7, 11, 13, 17], cutoff: 100_000),
            introduction: "Now you may use seven primes: 2, 3, 5, 7, 11, 13, and 17. The search goes to 100,000.",
            questions: [
                .init(prompt: "How many sums are there with a total up to 100,000?",
                      kind: .solutionCount([90, 300, 1_368, 20_000]),
                      explanation: "Each extra prime adds many more numbers to combine, so the list grows quickly."),
                .init(prompt: "Can you stop searching here?",
                      kind: .verdict,
                      explanation: "A hundred thousand sounds like a lot, but even the app’s unproven rule would need a search past 260 billion."),
                .init(prompt: "What does this search prove?",
                      kind: .reason([
                        "That larger sums are too rare to matter.",
                        "That the list is complete for totals up to 100,000, and nothing beyond that.",
                        "That about the same number of sums lie beyond 100,000.",
                      ], correct: 1),
                      explanation: "That is still a real result. An honest answer says how far you looked."),
            ]),
        Challenge(
            id: "quality", title: "Hunt for quality", level: .further,
            task: .search(primes: [2, 3, 5, 7], cutoff: 4_375),
            introduction: "A sum has high quality when its total is large but the primes that built it are few and small. To compare, multiply together each different prime used in the sum, then see how far the total outgrows that number.",
            questions: [
                .init(prompt: "Which of these sums has the highest quality?",
                      kind: .bestSolution([Triple(a: 1, b: 8), Triple(a: 3, b: 125),
                                           Triple(a: 1, b: 2_400), Triple(a: 1, b: 4_374)]),
                      explanation: "Both 1 + 2,400 = 2,401 and 1 + 4,374 = 4,375 use all four primes, and 2 × 3 × 5 × 7 is only 210. The larger total wins."),
                .init(prompt: "Can you stop searching here?",
                      kind: .verdict,
                      explanation: "4,375 is the proven stopping point for these four primes, and the best sum is also the last one."),
                .init(prompt: "How do you get a high-quality sum?",
                      kind: .reason([
                        "Repeat small primes many times.",
                        "Use as many different primes as you can.",
                        "Make the two added numbers almost equal.",
                      ], correct: 0),
                      explanation: "4,374 is 2 × 3⁷ and 4,375 is 5⁴ × 7. Repeating a prime makes a number bigger, but each prime is only counted once."),
            ]),
        Challenge(
            id: "meet-the-wave", title: "Meet the wave", level: .further,
            task: .match(curveLevel: 11, waveLevel: 11),
            introduction: "Take the curve y² = x³ − 432x + 8208 and count its points at each of 165 primes. Then take a wave formula that never mentions the curve, multiply it out, and read off one number for each prime.",
            questions: [
                .init(prompt: "At how many of the 165 primes do the two lists agree?",
                      kind: .matchCount([4, 41, 83, 165]),
                      explanation: "Every single one. The curve and the wave carry the same information."),
                .init(prompt: "Does this check prove they agree at every prime?",
                      kind: .reason([
                        "Yes. 165 matches can’t be a coincidence.",
                        "No, but a published theorem covers the rest.",
                        "No, and nobody knows whether they always agree.",
                      ], correct: 1),
                      explanation: "The check covers primes up to 997. The modularity theorem, begun by Andrew Wiles and Richard Taylor, covers the rest. The app relies on it and doesn’t prove it."),
            ]),
        Challenge(
            id: "wrong-wave", title: "The impostor", level: .further,
            task: .match(curveLevel: 27, waveLevel: 36),
            introduction: "Here is a different curve, y² = x³ + 16, paired with a wave that belongs to another curve. There are 166 primes to compare.",
            questions: [
                .init(prompt: "At how many of the 166 primes do they still agree?",
                      kind: .matchCount([0, 5, 110, 166]),
                      explanation: "That’s about two thirds, even though the pair is wrong."),
                .init(prompt: "Why do they agree so often?",
                      kind: .reason([
                        "They are secretly the same after all.",
                        "The app made rounding errors.",
                        "At many primes both numbers are simply 0.",
                      ], correct: 2),
                      explanation: "Both numbers are 0 at 86 of the 110 agreements. A single mismatch is enough to show the pair is wrong, and here there are 56."),
            ]),
    ]
}

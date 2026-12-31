import Foundation

struct StoppingBound: Equatable, Sendable {
    enum Source: Equatable, Sendable {
        case twoPrimes(TwoPrimeDerivation)
        case published(tableURL: String)
        /// A complete argument that needs no search or table.
        case elementary(steps: [String])
        /// Assumes the unproven bound c < rad(abc)², where rad(abc) is at most `radical`.
        case conjectural(radical: Int)
    }

    let cutoff: Int
    /// Nil when the rule gives a cutoff without predicting the solutions.
    let solutionCount: Int?
    let largestSolutionC: Int?
    let source: Source

    var isConjectural: Bool {
        if case .conjectural = source { return true }
        return false
    }

    var isWithinSearchLimit: Bool { cutoff <= SearchParameters.maximumCutoff }

    static let authors = "Rafael von Känel and Benjamin Matschke"
    static let conjectureURL = "https://en.wikipedia.org/wiki/Abc_conjecture"
    static let paperURL = "https://arxiv.org/abs/1605.06079"
    private static let tables =
        "https://bmatschke.github.io/solving-classical-diophantine-equations/s-unit-equation/"

    static func matching(primes: [Int]) -> Self? {
        if primes.count == 2 {
            let derivation = TwoPrimeDerivation(primes: primes)
            return Self(cutoff: derivation.largestSolutionC ?? 2,
                        solutionCount: derivation.possibleTotals.count,
                        largestSolutionC: derivation.largestSolutionC,
                        source: .twoPrimes(derivation))
        }

        switch primes {
        case [2, 3, 5]:
            return published(cutoff: 128, count: 17, table: "solutions_2_3_5.txt")
        case [2, 3, 5, 7]:
            return published(cutoff: 4_375, count: 63, table: "solutions_2_3_5_7.txt")
        case [2, 3, 5, 7, 11]:
            return published(cutoff: 18_225, count: 190, table: "solutions_2_3_5_7_11.txt")
        case [2]:
            return onlyTwo
        default:
            return primes.contains(2) ? conjectural(primes: primes) : oddPrimesOnly
        }
    }

    private static let onlyTwo = Self(cutoff: 2, solutionCount: 1, largestSolutionC: 2, source: .elementary(steps: [
        "With 2 as the only allowed prime, a, b, and c are all powers of two.",
        "Since gcd(a, b) = 1, a and b cannot both be even. One of them is 1, and a ≤ b makes that a = 1.",
        "Then c = 1 + b. If b > 1, b is even and c is an odd number greater than 1, which is not a power of two. So b = 1, and the only solution is 1 + 1 = 2.",
    ]))

    private static let oddPrimesOnly = Self(cutoff: 2, solutionCount: 0, largestSolutionC: nil, source: .elementary(steps: [
        "Every allowed prime is odd, so a, b, and c are products of odd numbers and are all odd.",
        "The sum of two odd integers is even. So a + b cannot equal c, and no such triple exists at any size.",
    ]))

    /// Returns nil if the cutoff is too large to represent.
    private static func conjectural(primes: [Int]) -> Self? {
        var radical = 1
        for prime in primes {
            let (product, overflow) = radical.multipliedReportingOverflow(by: prime)
            if overflow { return nil }
            radical = product
        }
        let (cutoff, overflow) = radical.multipliedReportingOverflow(by: radical)
        return overflow ? nil : Self(cutoff: cutoff, solutionCount: nil, largestSolutionC: nil,
                                     source: .conjectural(radical: radical))
    }

    /// The reasoning behind rules the app derives itself. Empty for published tables.
    var argument: [String] {
        switch source {
        case .twoPrimes(let derivation): derivation.argument
        case .elementary(let steps): steps
        case .conjectural(let radical): [
            "Assumption: every coprime triple a + b = c satisfies c < rad(abc)², where rad(abc) is the product of the distinct primes dividing a, b, and c. This says that no triple has abc quality 2 or more. It is sharper than the general abc statement, which allows exceptions up to a constant, so a proof of abc alone does not establish it. The app treats it as unproven.",
            "Only the allowed primes can divide a, b, and c, so rad(abc) is at most their product, \(radical).",
            "Under the assumption, every solution has c < \(radical)² = \(cutoff). Searching through that cutoff would then find them all.",
        ]
        case .published: []
        }
    }

    private static func published(cutoff: Int, count: Int, table: String) -> Self {
        Self(cutoff: cutoff, solutionCount: count, largestSolutionC: cutoff,
             source: .published(tableURL: tables + table))
    }
}

struct TwoPrimeDerivation: Equatable, Sendable {
    let primes: [Int]

    // SearchParameters normalizes the two distinct, validated primes in ascending order.
    private var oddPrime: Int? { primes[0] == 2 ? primes[1] : nil }

    var possibleTotals: [Int] {
        guard let q = oddPrime else { return [] }
        var totals = [2]
        if Self.isPowerOfTwo(q - 1) { totals.append(q) }
        if Self.isPowerOfTwo(q + 1) { totals.append(q + 1) }
        if q == 3 { totals.append(9) }
        return totals
    }

    var largestSolutionC: Int? { possibleTotals.max() }

    var argument: [String] {
        guard let q = oddPrime else {
            return [
                "Both allowed primes are odd, so a, b, and c would all be odd. The sum of two odd integers is even, so no such triple exists.",
            ]
        }

        let minus = Self.isPowerOfTwo(q - 1) ? "is" : "is not"
        let plus = Self.isPowerOfTwo(q + 1) ? "is" : "is not"

        return [
            "Because a + b = c and gcd(a, b) = 1, the three terms are pairwise coprime. With only two primes available, at least one term is 1. Since c > b and a ≤ b, that term is a. The case b = 1 gives 1 + 1 = 2.",
            "For b > 1, b and c must be powers of different primes. Write q = \(q). The remaining cases are qⁿ − 1 = 2ᵐ and qⁿ + 1 = 2ᵐ, with m and n positive.",
            "If n > 1 is odd, factoring qⁿ − 1 by q − 1 or qⁿ + 1 by q + 1 leaves an odd integer greater than 1. Neither expression can then be a power of two.",
            "If n is even, qⁿ + 1 is 2 modulo 8 and greater than 2, so it is not a power of two. For qⁿ − 1, the factors qⁿ⁄² − 1 and qⁿ⁄² + 1 are powers of two differing by 2. They can only be 2 and 4. This gives q = 3, n = 2, and 1 + 8 = 9.",
            "For n = 1, q − 1 = \(q - 1) \(minus) a power of two, and q + 1 = \(q + 1) \(plus) a power of two. The possible totals are \(possibleTotals.sorted().map(String.init).joined(separator: ", ")).",
        ]
    }

    private static func isPowerOfTwo(_ value: Int) -> Bool {
        value > 0 && value & (value - 1) == 0
    }
}

enum SearchCoverage: Equatable, Sendable {
    case bounded
    case belowStoppingCutoff(StoppingBound)
    case complete(StoppingBound)
    /// Searched far enough, provided the bound's unproven assumption is true.
    case conditional(StoppingBound)
    case boundMismatch(StoppingBound)

    init(result: SearchResult) {
        guard let bound = StoppingBound.matching(primes: result.parameters.primes) else {
            self = .bounded
            return
        }
        guard result.parameters.cutoff >= bound.cutoff else {
            self = .belowStoppingCutoff(bound)
            return
        }

        if bound.isConjectural {
            let largest = result.solutions.last?.c ?? 0
            self = largest < bound.cutoff ? .conditional(bound) : .boundMismatch(bound)
            return
        }

        let agrees = result.solutions.count == bound.solutionCount
            && result.solutions.last?.c == bound.largestSolutionC
        self = agrees ? .complete(bound) : .boundMismatch(bound)
    }

    var stoppingBound: StoppingBound? {
        switch self {
        case .bounded: nil
        case .belowStoppingCutoff(let bound), .complete(let bound), .conditional(let bound),
             .boundMismatch(let bound): bound
        }
    }
}

extension SearchResult {
    var coverage: SearchCoverage { SearchCoverage(result: self) }

    private var numberedArgument: [String] {
        (coverage.stoppingBound?.argument ?? []).enumerated().map { "\($0.offset + 1). \($0.element)" }
    }

    var evidenceReport: String {
        var lines = [
            "MathProofBound — Search report",
            "",
            "Equation: a + b = c",
            "Domain: positive integers with a ≤ b and gcd(a, b) = 1.",
            "Allowed prime divisors of a, b, and c: \(parameters.primes.map(String.init).joined(separator: ", ")).",
            "Searched through c = \(parameters.cutoff).",
            "Allowed integers at or below the cutoff: \(candidateCount).",
            "Solutions in the searched range: \(solutions.count).",
            "",
        ]

        switch coverage {
        case .bounded:
            lines.append("Coverage: complete within the searched range. This prime set has no stopping rule in the app.")
        case .belowStoppingCutoff(let bound) where bound.isConjectural:
            lines.append("Coverage: complete within the searched range. No proven stopping rule is available in the app. A conditional cutoff, c = \(bound.cutoff), depends on the assumption below.")
        case .belowStoppingCutoff(let bound):
            lines.append("Coverage: complete within the searched range. Search through c = \(bound.cutoff) to verify the full list.")
        case .conditional(let bound):
            lines.append("Coverage: complete within the searched range. CONDITIONAL beyond it: this is the full list for these primes only if the unproven assumption below holds. The conditional cutoff is c = \(bound.cutoff).")
        case .complete(let bound):
            lines.append("Coverage: all solutions for these allowed primes. The stopping rule bounds every solution by c ≤ \(bound.cutoff), and the enumeration matches its expected count and largest total.")
        case .boundMismatch(let bound) where bound.isConjectural:
            lines.append("Coverage: complete within the searched range. A solution lies at or above the conditional cutoff, which would contradict the assumption below. Check this result independently.")
        case .boundMismatch:
            lines.append("Coverage: global completeness withheld. The computed result disagrees with the stopping rule.")
        }

        switch coverage.stoppingBound?.source {
        case .twoPrimes:
            lines += ["", "Cutoff derivation: elementary two-prime argument"] + numberedArgument
        case .elementary:
            lines += ["", "Cutoff derivation: elementary argument"] + numberedArgument
        case .conjectural:
            lines += ["", "Conditional cutoff: depends on an unproven bound"] + numberedArgument
            lines.append("Background: \(StoppingBound.conjectureURL)")
        case .published(let table):
            lines += [
                "",
                "Cutoff source: \(StoppingBound.authors), complete S-unit classification.",
                "Classification table: \(table)",
                "Research paper: \(StoppingBound.paperURL)",
            ]
        case nil:
            break
        }

        lines += [
            "",
            "Method: start at 1 and generate all products of the allowed primes up to the cutoff. Enumerate candidate pairs a ≤ b, retain sums c at or below the cutoff that are also in the generated set, and check gcd(a, b) = 1.",
            "",
            "Quality: log c / log rad(abc), where rad(abc) is the product of the distinct primes dividing a, b, and c. Values are rounded to four decimals. Above 1 means c is larger than rad(abc).",
            "Solutions with quality above 1: \(hitCount).",
            "",
            "Solutions (a,b,c) with quality",
            "a,b,c,quality",
        ]
        lines += scored.map { "\($0.a),\($0.b),\($0.c),\(String(format: "%.4f", $0.quality))" }
        return lines.joined(separator: "\n") + "\n"
    }
}

extension SearchResult {
    var headline: String {
        let count = solutions.count
        let label = count == 1 ? "1 solution" : "\(count.formatted()) solutions"
        switch coverage {
        case .complete:
            if count == 0 { return "No solutions for these primes" }
            return count == 1 ? "Found the only solution" : "Found all \(label)"
        default:
            return "Found \(label) up to \(parameters.cutoff.formatted())"
        }
    }

    var coverageExplanation: String {
        switch coverage {
        case .complete(let bound) where bound.solutionCount == 0:
            return "These primes cannot form a solution at any size."
        case .complete(let bound):
            return "The stopping rule rules out further solutions above \(bound.cutoff.formatted())."
        case .conditional:
            return "This is the full list if c < rad(abc)² always holds. That bound is unproven, so larger totals are not ruled out."
        case .belowStoppingCutoff(let bound) where bound.isConjectural:
            return "This search leaves totals above \(parameters.cutoff.formatted()) unchecked."
        case .belowStoppingCutoff(let bound):
            return "Search through \(bound.cutoff.formatted()) to verify the full list."
        case .bounded:
            return "This search leaves totals above \(parameters.cutoff.formatted()) unchecked."
        case .boundMismatch(let bound) where bound.isConjectural:
            return "A solution lies at or above the conditional cutoff. That would contradict the assumed bound, so check it independently."
        case .boundMismatch:
            return "Global verification is withheld because the result disagrees with the stopping rule."
        }
    }
}

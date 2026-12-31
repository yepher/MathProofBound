import Foundation

struct StoppingBound: Equatable, Sendable {
    enum Source: Equatable, Sendable {
        case twoPrimes(TwoPrimeDerivation)
        case published(tableURL: String)
    }

    let cutoff: Int
    let solutionCount: Int
    let largestSolutionC: Int?
    let source: Source

    static let authors = "Rafael von Känel and Benjamin Matschke"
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
        default:
            return nil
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

        let agrees = result.solutions.count == bound.solutionCount
            && result.solutions.last?.c == bound.largestSolutionC
        self = agrees ? .complete(bound) : .boundMismatch(bound)
    }

    var stoppingBound: StoppingBound? {
        switch self {
        case .bounded: nil
        case .belowStoppingCutoff(let bound), .complete(let bound), .boundMismatch(let bound): bound
        }
    }
}

extension SearchResult {
    var coverage: SearchCoverage { SearchCoverage(result: self) }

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
        case .belowStoppingCutoff(let bound):
            lines.append("Coverage: complete within the searched range. Search through c = \(bound.cutoff) to verify the full list.")
        case .complete(let bound):
            lines.append("Coverage: all solutions for these allowed primes. The stopping rule bounds every solution by c ≤ \(bound.cutoff), and the enumeration matches its expected count and largest total.")
        case .boundMismatch:
            lines.append("Coverage: global completeness withheld. The computed result disagrees with the stopping rule.")
        }

        switch coverage.stoppingBound?.source {
        case .twoPrimes(let derivation):
            lines += ["", "Cutoff derivation: elementary two-prime argument"]
            for (index, step) in derivation.argument.enumerated() {
                lines.append("\(index + 1). \(step)")
            }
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
            "Solutions (a,b,c)",
            "a,b,c",
        ]
        lines += solutions.map { "\($0.a),\($0.b),\($0.c)" }
        return lines.joined(separator: "\n") + "\n"
    }
}

extension SearchResult {
    var headline: String {
        let count = solutions.count
        let label = count == 1 ? "1 solution" : "\(count.formatted()) solutions"
        switch coverage {
        case .complete:
            return count == 0 ? "No solutions for these primes" : "Found all \(label)"
        default:
            return "Found \(label) up to \(parameters.cutoff.formatted())"
        }
    }

    var coverageExplanation: String {
        switch coverage {
        case .complete(let bound):
            return "The stopping rule rules out further solutions above \(bound.cutoff.formatted())."
        case .belowStoppingCutoff(let bound):
            return "Search through \(bound.cutoff.formatted()) to verify the full list."
        case .bounded:
            return "This search leaves totals above \(parameters.cutoff.formatted()) unchecked."
        case .boundMismatch:
            return "Global verification is withheld because the result disagrees with the stopping rule."
        }
    }
}

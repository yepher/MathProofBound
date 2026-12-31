import Foundation

struct SearchComparison: Sendable {
    let lower: SearchResult
    let higher: SearchResult

    init(_ first: SearchResult, _ second: SearchResult) throws {
        guard first.parameters.primes == second.parameters.primes else { throw InputError.differentPrimes }
        guard first.parameters.cutoff != second.parameters.cutoff else { throw InputError.sameCutoff }
        let order = first.parameters.cutoff < second.parameters.cutoff
        lower = order ? first : second
        higher = order ? second : first
    }

    var added: [Triple] {
        higher.solutions.filter { $0.c > lower.parameters.cutoff }
    }

    var report: String {
        let rows = added.map { "\($0.a),\($0.b),\($0.c)" }
        return ([
            "MathProofBound — Cutoff comparison",
            "Allowed prime divisors: \(lower.parameters.primes.map(String.init).joined(separator: ", ")).",
            "Lower cutoff: \(lower.parameters.cutoff). \(lower.coverage.reportLabel).",
            "Higher cutoff: \(higher.parameters.cutoff). \(higher.coverage.reportLabel).",
            "Additional solutions: \(rows.count).",
            "",
            "Additional solutions (a,b,c)",
            "a,b,c",
        ] + rows + [
            "",
            "LOWER CUTOFF REPORT",
            lower.evidenceReport,
            "HIGHER CUTOFF REPORT",
            higher.evidenceReport,
        ]).joined(separator: "\n")
    }

    enum InputError: LocalizedError {
        case sameCutoff
        case differentPrimes

        var errorDescription: String? {
            switch self {
            case .sameCutoff: "Enter a different cutoff to compare the two searches."
            case .differentPrimes: "Both searches must use the same allowed primes."
            }
        }
    }
}

extension SearchCoverage {
    var reportLabel: String {
        switch self {
        case .complete: "All solutions verified"
        case .conditional: "Complete if c < rad(abc)² holds"
        case .bounded, .belowStoppingCutoff: "Complete within cutoff"
        case .boundMismatch: "Global verification withheld"
        }
    }

    var verifiesAll: Bool {
        if case .complete = self { return true }
        return false
    }
}

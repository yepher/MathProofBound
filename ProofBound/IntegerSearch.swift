import Foundation

struct SearchParameters: Equatable, Sendable {
    static let maximumPrime = 1_000_000
    static let maximumCutoff = 1_000_000_000

    let primes: [Int]
    let cutoff: Int

    init(primes: [Int], cutoff: Int) {
        self.primes = primes
        self.cutoff = cutoff
    }

    init(primeInput: String, cutoffInput: String) throws {
        let parts = primeInput.split { $0.isWhitespace || $0 == "," }
        guard !parts.isEmpty else { throw InputError.missingPrimes }
        let values = try parts.map { part in
            guard let value = Int(part), (2...Self.maximumPrime).contains(value),
                  Self.isPrime(value) else {
                throw InputError.invalidPrime(String(part))
            }
            return value
        }
        guard let cutoff = Int(cutoffInput.trimmingCharacters(in: .whitespacesAndNewlines)),
              (2...Self.maximumCutoff).contains(cutoff) else {
            throw InputError.invalidCutoff
        }

        self.init(primes: Array(Set(values)).sorted(), cutoff: cutoff)
    }

    private static func isPrime(_ value: Int) -> Bool {
        if value == 2 { return true }
        if value.isMultiple(of: 2) { return false }
        var divisor = 3
        while divisor <= value / divisor {
            if value.isMultiple(of: divisor) { return false }
            divisor += 2
        }
        return true
    }

    enum InputError: LocalizedError {
        case missingPrimes
        case invalidPrime(String)
        case invalidCutoff

        var errorDescription: String? {
            switch self {
            case .missingPrimes:
                "Enter at least one allowed prime."
            case .invalidPrime(let value):
                "“\(value)” must be a prime between 2 and 1,000,000."
            case .invalidCutoff:
                "Enter a cutoff between 2 and 1,000,000,000."
            }
        }
    }
}

struct Triple: Codable, Hashable, Identifiable, Sendable {
    var id: Self { self }
    let a: Int
    let b: Int
    var c: Int { a + b }
}

struct SearchResult: Sendable {
    let parameters: SearchParameters
    let candidateCount: Int
    let solutions: [Triple]
    let scored: [ScoredSolution]

    init(parameters: SearchParameters, candidateCount: Int, solutions: [Triple]) {
        self.parameters = parameters
        self.candidateCount = candidateCount
        self.solutions = solutions
        scored = solutions.map { ScoredSolution($0, primes: parameters.primes) }
    }
}

enum IntegerSearch {
    /// Pair checks grow with the square of this count, so larger searches are refused up front.
    static let maximumCandidates = 100_000

    enum SearchError: LocalizedError {
        case tooManyCandidates

        var errorDescription: String? {
            "This search needs more than \(IntegerSearch.maximumCandidates.formatted()) allowed integers. Use fewer primes or a lower cutoff."
        }
    }

    /// Every product of the allowed primes up to the cutoff, in ascending order. Nil if there are more than `maximum`.
    static func allowedIntegers(_ parameters: SearchParameters, maximum: Int) throws -> [Int]? {
        var values: Set<Int> = [1]
        var frontier = [1]
        var position = 0

        while position < frontier.count {
            try Task.checkCancellation()
            let value = frontier[position]
            position += 1
            for prime in parameters.primes {
                if prime > parameters.cutoff / value { break }
                let product = value * prime
                if values.insert(product).inserted {
                    frontier.append(product)
                }
            }
            if frontier.count > maximum { return nil }
        }
        return frontier.sorted()
    }

    static func run(_ parameters: SearchParameters) throws -> SearchResult {
        guard let candidates = try allowedIntegers(parameters, maximum: maximumCandidates) else {
            throw SearchError.tooManyCandidates
        }
        let values = Set(candidates)
        var solutions: [Triple] = []
        for (index, a) in candidates.enumerated() {
            try Task.checkCancellation()
            if a > parameters.cutoff / 2 { break }
            for b in candidates[index...] {
                if b > parameters.cutoff - a { break }
                if values.contains(a + b), gcd(a, b) == 1 {
                    solutions.append(Triple(a: a, b: b))
                }
            }
        }

        solutions.sort { ($0.c, $0.a) < ($1.c, $1.a) }
        return SearchResult(parameters: parameters, candidateCount: candidates.count, solutions: solutions)
    }

    static func factors(_ value: Int, in primes: [Int]) -> String {
        guard value > 1 else { return "1" }
        var rest = value
        var factors: [String] = []
        let superscripts = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        for prime in primes {
            var exponent = 0
            while rest.isMultiple(of: prime) {
                exponent += 1
                rest /= prime
            }
            if exponent > 0 {
                let power = exponent == 1 ? "" : String(String(exponent).compactMap { digit in
                    digit.wholeNumberValue.map { superscripts[$0] }
                })
                factors.append("\(prime)\(power)")
            }
            if rest == 1 { break }
        }
        return factors.joined(separator: " × ")
    }

    /// The distinct primes dividing a positive value, in ascending order.
    static func primeDivisors(_ value: Int) -> [Int] {
        var rest = value
        var primes: [Int] = []
        var divisor = 2
        while divisor <= rest / divisor {
            if rest.isMultiple(of: divisor) {
                primes.append(divisor)
                while rest.isMultiple(of: divisor) { rest /= divisor }
            }
            divisor += divisor == 2 ? 1 : 2
        }
        if rest > 1 { primes.append(rest) }
        return primes
    }

    static func gcd(_ a: Int, _ b: Int) -> Int {
        var x = a
        var y = b
        while y != 0 {
            (x, y) = (y, x % y)
        }
        return x
    }
}

import Foundation

/// The Frey curve y² = x(x − a)(x + b) of a coprime sum a + b = c.
/// Its roots 0, a, and −b are apart by exactly a, b, and c, so an odd prime makes two of them collide
/// exactly when it divides one of the three numbers.
struct SolutionCurve: Equatable, Sendable {
    /// The part of the sum a prime divides, and so which two roots collide.
    enum Part: String, Sendable { case a, b, c }

    struct Reduction: Equatable, Sendable {
        let prime: Int
        /// Points with coordinates modulo the prime, without the one at infinity.
        let points: [BridgePoint]
        /// Nil at primes where the curve stays smooth.
        let broken: Part?
        /// Where the colliding roots meet.
        let doublePoint: BridgePoint?
        /// Which kind of crossing. Never a cusp, because all three roots can’t meet.
        let kind: CurveBreak?

        var pointCount: Int { points.count + 1 }
        var trace: Int { prime + 1 - pointCount }
    }

    struct WaveMatch: Equatable, Sendable {
        let level: Int
        let primeCount: Int
    }

    struct Factor: Equatable, Sendable {
        let prime: Int
        let exponent: Int
    }

    static let primeLimit = CurveInput.primeLimit
    static let oddPrimes = (3...primeLimit).filter { value in
        !value.isMultiple(of: 2) && !stride(from: 3, through: Int(Double(value).squareRoot()), by: 2).contains { value.isMultiple(of: $0) }
    }

    let a: Int
    let b: Int
    var c: Int { a + b }

    /// Nil unless a and b are positive, share no prime factor, and are within the app’s search range.
    init?(a: Int, b: Int) {
        let range = 1...SearchParameters.maximumCutoff
        guard range.contains(a), range.contains(b), IntegerSearch.gcd(a, b) == 1 else { return nil }
        self.a = a
        self.b = b
    }

    var swapped: SolutionCurve { SolutionCurve(a: b, b: a)! }
    var sum: String { "\(a.formatted()) + \(b.formatted()) = \(c.formatted())" }
    var equation: String { "y² = x(x − \(a))(x + \(b))" }

    /// The prime factorization of a × b × c, in ascending order.
    var factors: [Factor] {
        var exponents: [Int: Int] = [:]
        for value in [a, b, c] {
            var rest = value
            var divisor = 2
            while divisor <= rest / divisor {
                while rest.isMultiple(of: divisor) {
                    exponents[divisor, default: 0] += 1
                    rest /= divisor
                }
                divisor += divisor == 2 ? 1 : 2
            }
            if rest > 1 { exponents[rest, default: 0] += 1 }
        }
        return exponents.sorted { $0.key < $1.key }.map { Factor(prime: $0.key, exponent: $0.value) }
    }

    var brokenPrimes: [Int] { factors.map(\.prime).filter { $0 != 2 } }

    /// 16(abc)², kept factored because it can be far too large for an Int.
    var discriminant: [Factor] {
        // One of a, b, and c is always even, so 2 is always a factor.
        factors.map { Factor(prime: $0.prime, exponent: 2 * $0.exponent + ($0.prime == 2 ? 4 : 0)) }
    }

    var discriminantText: String {
        let superscripts = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        return discriminant.map { factor in
            "\(factor.prime)" + String(String(factor.exponent).compactMap { $0.wholeNumberValue.map { superscripts[$0] } })
        }.joined(separator: " × ")
    }

    func value(of part: Part) -> Int {
        switch part {
        case .a: a
        case .b: b
        case .c: c
        }
    }

    /// Counts points modulo an odd prime.
    func reduction(at p: Int) -> Reduction {
        var squareRoots = Array(repeating: [Int](), count: p)
        for y in 0..<p { squareRoots[y * y % p].append(y) }
        let points = (0..<p).flatMap { x in
            squareRoots[rightSide(x, p)].map { BridgePoint(x: x, y: $0) }
        }
        // At most one applies, because a, b, and c share no primes.
        let broken: Part? = a.isMultiple(of: p) ? .a : b.isMultiple(of: p) ? .b : c.isMultiple(of: p) ? .c : nil
        let meeting = broken.map { BridgePoint(x: $0 == .c ? a % p : 0, y: 0) }
        let kind = broken.map { part in
            switch part {
            case .a: CurveBreak(double: 0, other: -(b % p), prime: p)
            case .b: CurveBreak(double: 0, other: a % p, prime: p)
            case .c: CurveBreak(double: a % p, other: 0, prime: p)
            }
        }
        return Reduction(prime: p, points: points, broken: broken, doublePoint: meeting, kind: kind)
    }

    private func rightSide(_ x: Int, _ p: Int) -> Int {
        x * ((x - a % p + p) % p) % p * ((x + b % p) % p) % p
    }

    /// p + 1 − N, without listing the points.
    func trace(at p: Int) -> Int {
        var roots = Array(repeating: 0, count: p)
        for y in 0..<p { roots[y * y % p] += 1 }
        return p - (0..<p).reduce(0) { $0 + roots[rightSide($1, p)] }
    }

    /// A wave in the app that agrees at every compared prime. Leaves out primes that divide the level or break the curve.
    func waveMatch() -> WaveMatch? {
        var known: [Int: Int] = [:]
        for pair in CurveWavePair.all {
            let wave = pair.waveCoefficients(through: Self.primeLimit)
            var count = 0
            let agrees = Self.oddPrimes.allSatisfy { p in
                guard !pair.level.isMultiple(of: p), ![a, b, c].contains(where: { $0.isMultiple(of: p) }) else { return true }
                count += 1
                let value = known[p] ?? trace(at: p)
                known[p] = value
                return value == wave[p]
            }
            if agrees { return WaveMatch(level: pair.level, primeCount: count) }
        }
        return nil
    }

    /// Small primes, plus any larger ones that break the curve and can still be drawn.
    var shownPrimes: [Int] {
        Self.oddPrimes.filter { $0 < 100 } + brokenPrimes.filter { (100...Self.primeLimit).contains($0) }
    }

    func explanation(of reduction: Reduction) -> String {
        guard let part = reduction.broken else {
            return "\(reduction.prime) divides none of a, b, and c, so the three roots stay apart and the curve stays smooth."
        }
        let roots = switch part {
        case .a: "0 and a"
        case .b: "0 and −b"
        case .c: "a and −b"
        }
        return "\(reduction.prime) divides \(part.rawValue) = \(value(of: part).formatted()), which is the gap between the roots \(roots). Modulo \(reduction.prime) they land on the same spot, and the curve gets a double point there."
    }

    static let twoNote = "The prime 2 follows its own rule. It isn’t drawn here, but the curve’s own wave includes it."
    static let waveScope = "The modularity theorem says that every curve of this kind has a matching wave. The app does not prove it."

    func evidenceReport(wave: SolutionWave?) -> String {
        ([
            "MathProofBound — Curve of a solution",
            "",
            "Sum: \(a) + \(b) = \(c), with gcd(a, b) = 1.",
            "Frey curve: \(equation).",
            "Discriminant of this equation: 16(abc)² = \(discriminantText).",
            "Odd primes where it breaks: \(brokenPrimes.isEmpty ? "none" : brokenPrimes.map(String.init).joined(separator: ", ")).",
            "",
            "Why: the roots 0, a, and −b are apart by a, b, and c. An odd prime makes two roots equal exactly when it divides one of those numbers. All three can never meet, because a, b, and c share no primes.",
            Self.twoNote,
            "",
        ] + (waveMatch().map { [
            "Built-in waves: agrees with the app’s level \($0.level) wave at all \($0.primeCount) primes compared, up to \(Self.primeLimit).",
        ] } ?? ["Built-in waves: none of the six agrees with this curve."]) + [
            Self.waveScope,
            "",
        ] + (wave.map { [
            "The curve’s own wave: level \($0.level), built from this curve’s point counts.",
            "First terms: \($0.seriesText)",
            "Symmetry test: f(-1/(Nz)) = \($0.sign == 1 ? "-" : "")N z^2 f(z), with N = \($0.level). The sign is the one that fits better.",
            $0.testText,
            "Control: \($0.changedText)",
            SolutionWave.scope,
            "",
        ] } ?? ["The curve’s own wave: not built, because its level is too large for the app.", ""]) + [
            "N counts the points modulo p on this equation, including the point at infinity.",
            "prime,N,p + 1 - N,status",
        ] + shownPrimes.map { prime in
            let row = reduction(at: prime)
            return "\(prime),\(row.pointCount),\(row.trace),\(row.broken.map { "breaks (divides \($0.rawValue)), \(row.kind?.name.lowercased() ?? "")" } ?? "smooth")"
        }).joined(separator: "\n") + "\n"
    }
}

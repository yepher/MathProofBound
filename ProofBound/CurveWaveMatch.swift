import Foundation

/// An elliptic curve and the modular form ("wave") with the same level.
/// Levels 11, 14, 15, 27, 32, and 36 each have exactly one weight-two newform, and it is an eta product.
struct CurveWavePair: Identifiable, Hashable, Sendable {
    /// One factor ∏ (1 − q^(step·n))^power of the eta product, over n ≥ 1.
    struct WaveFactor: Hashable, Sendable {
        let step: Int
        let power: Int
    }

    var id: Int { level }
    let level: Int
    let a: Int
    let b: Int
    let factors: [WaveFactor]

    private init(_ level: Int, a: Int, b: Int, _ factors: [(Int, Int)]) {
        self.level = level
        self.a = a
        self.b = b
        self.factors = factors.map { WaveFactor(step: $0.0, power: $0.1) }
    }

    static let all = [
        CurveWavePair(11, a: -432, b: 8208, [(1, 2), (11, 2)]),
        CurveWavePair(14, a: -675, b: 13662, [(1, 1), (2, 1), (7, 1), (14, 1)]),
        CurveWavePair(15, a: -27, b: 8694, [(1, 1), (3, 1), (5, 1), (15, 1)]),
        CurveWavePair(27, a: 0, b: 16, [(3, 2), (9, 2)]),
        CurveWavePair(32, a: -1, b: 0, [(4, 2), (8, 2)]),
        CurveWavePair(36, a: 0, b: 1, [(6, 4)]),
    ]

    var equation: String { "y² = " + BridgePolynomial.text([1, 0, a, b], variable: "x") }

    var waveFormula: String {
        let superscripts = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        func raised(_ value: Int) -> String {
            value == 1 ? "" : String(String(value).compactMap { $0.wholeNumberValue.map { superscripts[$0] } })
        }
        return "q ∏ " + factors.map { "(1 − q\(raised($0.step))ⁿ)\(raised($0.power))" }.joined()
    }

    /// Coefficients of the wave through q^limit, found only by multiplying out its product formula.
    func waveCoefficients(through limit: Int) -> [Int] {
        var product = Array(repeating: 0, count: limit)
        product[0] = 1
        for factor in factors {
            for _ in 0..<factor.power {
                for shift in stride(from: factor.step, to: limit, by: factor.step) {
                    for index in stride(from: limit - 1, through: shift, by: -1) {
                        product[index] -= product[index - shift]
                    }
                }
            }
        }
        return [0] + product
    }
}

struct PrimeComparison: Identifiable, Equatable, Sendable {
    var id: Int { prime }
    let prime: Int
    let pointCount: Int
    /// p + 1 − N, from counting points.
    let curveValue: Int
    /// The coefficient of q^p, from the wave's product formula.
    let waveValue: Int

    var matches: Bool { curveValue == waveValue }
}

struct CurveWaveComparison: Sendable {
    static let primeLimit = CurveInput.primeLimit

    let curve: CurveWavePair
    let wave: CurveWavePair
    let rows: [PrimeComparison]

    /// Uses primes from 5 through 997, leaving out any that divide either level.
    init(curve: CurveWavePair, wave: CurveWavePair) {
        self.curve = curve
        self.wave = wave
        let coefficients = wave.waveCoefficients(through: Self.primeLimit)
        rows = (5...Self.primeLimit).compactMap { p in
            guard curve.level % p != 0, wave.level % p != 0,
                  let input = try? CurveInput(aText: String(curve.a), bText: String(curve.b), primeText: String(p)) else {
                return nil
            }
            let result = MathBridge.compute(input)
            return PrimeComparison(prime: p, pointCount: result.pointCount,
                                   curveValue: result.trace, waveValue: coefficients[p])
        }
    }

    var isIntendedPair: Bool { curve == wave }
    var matchCount: Int { rows.count(where: \.matches) }
    var matchesAll: Bool { matchCount == rows.count }
    var zeroMatchCount: Int { rows.count { $0.matches && $0.curveValue == 0 } }

    var headline: String {
        matchesAll ? "They match at all \(rows.count) primes" : "They agree at only \(matchCount) of \(rows.count) primes"
    }

    var explanation: String {
        if matchesAll {
            return "One list comes from counting points on the curve. The other comes from multiplying out the wave’s formula, which never mentions the curve."
        }
        guard zeroMatchCount > 0 else {
            return "This wave belongs to a different curve. The few agreements are coincidences."
        }
        return "This wave belongs to a different curve. At \(zeroMatchCount) of the \(matchCount) agreements, both values are simply 0."
    }

    static let scope = "This run checks primes through \(primeLimit). For larger primes the match rests on a published result, the modularity theorem, begun by Andrew Wiles and Richard Taylor and completed in 2001 by Breuil, Conrad, Diamond, and Taylor. The app does not prove it."

    var evidenceReport: String {
        ([
            "MathProofBound — Curve and wave match",
            "",
            "Curve: \(curve.equation) (level \(curve.level)).",
            "Wave: \(waveText) (level \(wave.level)), with the product over n ≥ 1.",
            "Result: \(headline).",
            explanation,
            "",
            "Curve value: p + 1 − N, where N counts the points modulo p, including the point at infinity.",
            "Wave value: the coefficient of q^p after multiplying out the product formula.",
            "Primes: 5 through \(Self.primeLimit), leaving out primes that divide either level.",
            "Both calculations use exact integers and share no intermediate results.",
            "",
            isIntendedPair ? "Scope: \(Self.scope)" : "Scope: this is a deliberate mismatch between two different levels.",
            "",
            "prime,points,curve value,wave value,match",
        ] + rows.map { "\($0.prime),\($0.pointCount),\($0.curveValue),\($0.waveValue),\($0.matches ? "yes" : "no")" })
            .joined(separator: "\n") + "\n"
    }

    private var waveText: String { wave.waveFormula }
}

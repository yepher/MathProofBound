import Foundation

/// The wave (weight-two modular form) of a solution’s curve, built from the curve’s own point counts.
///
/// Because it comes from the curve, agreeing with the point counts would show nothing. The real test is a symmetry
/// that the point counts don’t build in: f(−1/(Nz)) = −w·N·z²·f(z), where N is the level and w is 1 or −1.
struct SolutionWave: Equatable, Sendable {
    /// A point of the mirror picture. For a true wave the two heights are equal.
    struct MirrorPoint: Equatable, Sendable, Identifiable {
        var id: Double { position }
        /// log t, from −mirrorRange to mirrorRange.
        let position: Double
        /// t·f(it/√N)
        let height: Double
        /// The height at the opposite position, times w.
        let reflected: Double
    }

    struct SymmetryTest: Equatable, Sendable {
        let mirror: [MirrorPoint]
        /// The largest gap between the two sides at the test points, relative to the largest value there.
        let gap: Double

        var passes: Bool { gap < 1e-6 }
        /// How many digits agree, kept within what Double can support.
        var digits: Int { gap > 0 ? min(14, max(0, Int(-log10(gap)))) : 14 }
    }

    static let maximumTerms = 60_000
    static let mirrorRange = 0.9
    /// Test points x + iy, before dividing by √N. Most are off the axis that the mirror picture uses.
    static let testPoints: [(x: Double, y: Double)] = [(0.1, 0.8), (0.3, 0.9), (-0.2, 1.1), (0.45, 0.7), (0, 1.4), (-0.37, 0.95)]

    let level: Int
    /// Index n holds the coefficient of qⁿ.
    let coefficients: [Int]
    /// Which of the two possible signs the symmetry uses. Picked because it fits better.
    let sign: Int
    /// Heights of the real part along a line just above the real axis, over two repeats.
    let shape: [Double]
    let test: SymmetryTest
    /// The same test after adding 1 to the coefficient at `changedPrime`.
    let changedPrime: Int
    let changedTest: SymmetryTest

    /// Nil if the level needs more than `maximumTerms` coefficients, or if the task is cancelled.
    static func build(for curve: SolutionCurve) async -> SolutionWave? {
        SolutionWave(curve)
    }

    init?(_ curve: SolutionCurve) {
        guard let level = curve.level, let terms = Self.terms(level: level) else { return nil }
        var values: [Int: Int] = [2: curve.traceAtTwo]
        for prime in Self.primes(through: terms) where prime != 2 {
            if Task.isCancelled { return nil }
            values[prime] = curve.trace(at: prime)
        }
        let coefficients = Self.expand(values, level: level, terms: terms)
        let changedPrime = Self.primes(through: 100).first { !level.isMultiple(of: $0) }!
        values[changedPrime]! += 1
        let changed = Self.expand(values, level: level, terms: terms)

        let gaps = [1, -1].map { Self.gap(coefficients, level: level, sign: $0) }
        let sign = gaps[0] <= gaps[1] ? 1 : -1
        self.level = level
        self.coefficients = coefficients
        self.sign = sign
        self.changedPrime = changedPrime
        test = SymmetryTest(mirror: Self.mirror(coefficients, level: level, sign: sign), gap: gaps.min()!)
        changedTest = SymmetryTest(mirror: Self.mirror(changed, level: level, sign: sign),
                                   gap: Self.gap(changed, level: level, sign: sign))
        shape = (0...600).map { Self.value(coefficients, x: Double($0) / 300, y: 0.03).re }
    }

    /// Enough coefficients that the ones left out are too small to matter at every point used.
    static func terms(level: Int) -> Int? {
        let terms = max(250, 12 * Double(level).squareRoot() + 50)
        return terms <= Double(maximumTerms) ? Int(terms) : nil
    }

    /// The first few terms, such as q − q² + q³.
    var seriesText: String {
        let superscripts = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        var text = ""
        for (n, value) in coefficients.enumerated().filter({ $0.element != 0 }).prefix(8) {
            let power = n == 1 ? "" : String(String(n).compactMap { $0.wholeNumberValue.map { superscripts[$0] } })
            let size = abs(value) == 1 ? "" : String(abs(value))
            text += (text.isEmpty ? "" : value < 0 ? " − " : " + ") + size + "q" + power
        }
        return text + " + …"
    }

    // MARK: Building

    private static func primes(through limit: Int) -> [Int] {
        var composite = Array(repeating: false, count: limit + 1)
        return (2...limit).filter { value in
            guard !composite[value] else { return false }
            for multiple in stride(from: value * value, through: limit, by: value) { composite[multiple] = true }
            return true
        }
    }

    /// Fills in every coefficient from the ones at primes: a(mn) = a(m)a(n) when m and n share no factor, and
    /// a(pᵏ) = a(p)a(pᵏ⁻¹) − p·a(pᵏ⁻²), without the last term when p divides the level.
    private static func expand(_ values: [Int: Int], level: Int, terms: Int) -> [Int] {
        var smallest = Array(0...terms)
        for prime in values.keys.sorted() {
            for multiple in stride(from: prime * prime, through: terms, by: prime) where smallest[multiple] == multiple {
                smallest[multiple] = prime
            }
        }
        var result = Array(repeating: 0, count: terms + 1)
        result[1] = 1
        for n in 2...terms {
            let prime = smallest[n]
            var rest = n
            while rest.isMultiple(of: prime) { rest /= prime }
            if rest > 1 {
                result[n] = result[rest] * result[n / rest]
            } else {
                let previous = n / prime
                let correction = previous.isMultiple(of: prime) && !level.isMultiple(of: prime) ? prime * result[previous / prime] : 0
                result[n] = values[prime]! * result[previous] - correction
            }
        }
        return result
    }

    // MARK: Testing

    /// f(x + iy) = Σ a(n)·e^(2πin(x + iy))
    private static func value(_ coefficients: [Int], x: Double, y: Double) -> (re: Double, im: Double) {
        let size = exp(-2 * .pi * y)
        let (stepRe, stepIm) = (size * cos(2 * .pi * x), size * sin(2 * .pi * x))
        var (re, im) = (0.0, 0.0)
        var (powerRe, powerIm) = (1.0, 0.0)
        for value in coefficients.dropFirst() {
            (powerRe, powerIm) = (powerRe * stepRe - powerIm * stepIm, powerRe * stepIm + powerIm * stepRe)
            re += Double(value) * powerRe
            im += Double(value) * powerIm
            if abs(powerRe) + abs(powerIm) < 1e-18 { break }
        }
        return (re, im)
    }

    private static func gap(_ coefficients: [Int], level: Int, sign: Int) -> Double {
        let root = Double(level).squareRoot()
        var (largest, gap) = (0.0, 0.0)
        for (x, y) in testPoints {
            // With z = (x + iy)/√N, −1/(Nz) = (−x + iy)/(√N·(x² + y²)) and N·z² = (x + iy)².
            let norm = x * x + y * y
            let left = value(coefficients, x: -x / norm / root, y: y / norm / root)
            let f = value(coefficients, x: x / root, y: y / root)
            let (squareRe, squareIm) = (x * x - y * y, 2 * x * y)
            let scale = -Double(sign)
            let right = (re: scale * (squareRe * f.re - squareIm * f.im), im: scale * (squareRe * f.im + squareIm * f.re))
            largest = max(largest, hypot(left.re, left.im), hypot(right.re, right.im))
            gap = max(gap, hypot(left.re - right.re, left.im - right.im))
        }
        return gap / largest
    }

    private static func mirror(_ coefficients: [Int], level: Int, sign: Int) -> [MirrorPoint] {
        let steps = 40
        let root = Double(level).squareRoot()
        let heights = (-steps...steps).map { index in
            let t = exp(mirrorRange * Double(index) / Double(steps))
            return t * value(coefficients, x: 0, y: t / root).re
        }
        return heights.indices.map { index in
            MirrorPoint(position: mirrorRange * Double(index - steps) / Double(steps), height: heights[index],
                        reflected: Double(sign) * heights[heights.count - 1 - index])
        }
    }

    // MARK: Wording

    static let scope = "This is strong numerical evidence, not a proof."

    var testText: String {
        test.passes
            ? "It passes. The two sides agree to about \(test.digits) digits at \(Self.testPoints.count) test points."
            : "It doesn’t pass here, so this may not be the curve’s true wave."
    }

    var changedText: String {
        let value = coefficients[changedPrime]
        return "Number \(changedPrime) is now \(value + 1) instead of \(value). ".replacingOccurrences(of: "-", with: "−")
            + (changedTest.passes ? "The symmetry still holds." : "The symmetry breaks: the gap is \(Self.percent(changedTest.gap)) of the wave’s largest value at the test points.")
    }

    private static func percent(_ value: Double) -> String {
        value < 0.0001 ? "less than 0.01%" : value.formatted(.percent.precision(.significantDigits(2)))
    }
}

extension SolutionCurve {
    /// The curve’s behavior at 2, which the other primes’ rule doesn’t cover.
    ///
    /// Exactly one of a, b, and c is even, so exactly two roots differ by an even number. Moving one of those two to
    /// 0 gives y² = x(x + E)(x + T) with E even and T odd, and the answer depends only on E and T.
    private var atTwo: (exponent: Int, trace: Int) {
        let e: Int, t: Int
        if a.isMultiple(of: 2) { (e, t) = (-a, b) }          // 0 and a
        else if b.isMultiple(of: 2) { (e, t) = (b, -a) }     // 0 and −b
        else { (e, t) = (a + b, a) }                         // a and −b, moving a to 0
        let power = e.trailingZeroBitCount
        let isOne = (t % 4 + 4) % 4 == 1
        guard power > 1 else { return (5, 0) }
        guard isOne else { return (4, 0) }
        guard power > 3 else { return (3, 0) }
        // Here the curve can be rewritten as Y² + XY = X³ + ((E + T − 1)/4)X² + (ET/16)X, which works modulo 2.
        let isEven = ((e + t - 1) / 4).isMultiple(of: 2)
        return power == 4 ? (0, isEven ? -1 : 1) : (1, isEven ? 1 : -1)
    }

    var traceAtTwo: Int { atTwo.trace }

    /// The odd primes that break the curve, multiplied together, times a power of 2. Nil if it’s too large for Int.
    var level: Int? {
        var level = 1 << atTwo.exponent
        for prime in brokenPrimes {
            let (next, overflow) = level.multipliedReportingOverflow(by: prime)
            if overflow { return nil }
            level = next
        }
        return level
    }
}

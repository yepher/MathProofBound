import Foundation

enum MathBridgeStage: Int, CaseIterable, Identifiable {
    case curve
    case frobenius
    case symmetricSquare
    case eulerFactor

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .curve: "Curve"
        case .frobenius: "Frobenius"
        case .symmetricSquare: "Symmetric square"
        case .eulerFactor: "Euler factor"
        }
    }

    var domain: String {
        switch self {
        case .curve: "Finite-field geometry"
        case .frobenius: "Arithmetic"
        case .symmetricSquare: "Representations"
        case .eulerFactor: "Analysis"
        }
    }

    var icon: String {
        switch self {
        case .curve: "circle.grid.3x3"
        case .frobenius: "arrow.trianglehead.clockwise.rotate.90"
        case .symmetricSquare: "square.stack.3d.up"
        case .eulerFactor: "function"
        }
    }
}

struct CurveInput: Equatable, Sendable {
    static let example = CurveInput(a: -1, b: 1, prime: 5)
    static let coefficientLimit = 100_000
    static let primeLimit = 997

    let a: Int
    let b: Int
    let prime: Int

    private init(a: Int, b: Int, prime: Int) {
        self.a = a
        self.b = b
        self.prime = prime
    }

    init(aText: String, bText: String, primeText: String) throws {
        let coefficientRange = -Self.coefficientLimit...Self.coefficientLimit
        guard let a = Int(aText.trimmingCharacters(in: .whitespacesAndNewlines)), coefficientRange.contains(a),
              let b = Int(bText.trimmingCharacters(in: .whitespacesAndNewlines)), coefficientRange.contains(b) else {
            throw InputError.invalidCoefficients
        }
        guard let p = Int(primeText.trimmingCharacters(in: .whitespacesAndNewlines)),
              (5...Self.primeLimit).contains(p), Self.isPrime(p) else {
            throw InputError.invalidPrime
        }

        self.init(a: a, b: b, prime: p)
        guard discriminant != 0 else { throw InputError.singularCurve }
        guard discriminant % p != 0 else { throw InputError.singularReduction(p) }
    }

    var discriminant: Int { -16 * (4 * a * a * a + 27 * b * b) }

    var equation: String {
        "y² = " + BridgePolynomial.text([1, 0, a, b], variable: "x")
    }

    private static func isPrime(_ value: Int) -> Bool {
        var divisor = 2
        while divisor <= value / divisor {
            if value % divisor == 0 { return false }
            divisor += 1
        }
        return true
    }

    enum InputError: LocalizedError {
        case invalidCoefficients
        case invalidPrime
        case singularCurve
        case singularReduction(Int)

        var errorDescription: String? {
            switch self {
            case .invalidCoefficients:
                "Enter integer coefficients A and B between −100,000 and 100,000."
            case .invalidPrime:
                "Enter a prime between 5 and 997 for the finite-field visualization."
            case .singularCurve:
                "The discriminant is zero. Choose a nonsingular curve."
            case .singularReduction(let p):
                "This equation is singular modulo \(p). Choose a prime that does not divide its discriminant."
            }
        }
    }
}

struct BridgePoint: Equatable, Sendable {
    let x: Int
    let y: Int
}

struct SpectrumPoint: Equatable, Sendable {
    let real: Double
    let imaginary: Double
}

enum BridgePolynomial {
    /// Coefficients in descending order.
    static func text(_ coefficients: [Int], variable: String, ascending: Bool = false) -> String {
        var terms: [String] = []
        let indices = ascending ? Array(coefficients.indices.reversed()) : Array(coefficients.indices)
        for index in indices where coefficients[index] != 0 {
            let value = coefficients[index]
            let exponent = coefficients.count - 1 - index
            let magnitude = abs(value)
            let scalar = magnitude == 1 && exponent > 0 ? "" : String(magnitude)
            let symbol: String
            switch exponent {
            case 0: symbol = ""
            case 1: symbol = variable
            case 2: symbol = variable + "²"
            case 3: symbol = variable + "³"
            default: symbol = variable + "^" + String(exponent)
            }
            let sign = terms.isEmpty ? (value < 0 ? "−" : "") : (value < 0 ? " − " : " + ")
            terms.append(sign + scalar + symbol)
        }
        return terms.isEmpty ? "0" : terms.joined()
    }
}

struct MathBridgeResult: Sendable {
    let input: CurveInput
    let points: [BridgePoint]

    var pointCount: Int { points.count + 1 }
    var trace: Int { input.prime + 1 - pointCount }
    var squareTrace: Int { trace * trace - input.prime }

    var frobeniusCoefficients: [Int] { [1, -trace, input.prime] }
    var squareCoefficients: [Int] {
        let p = input.prime
        return [1, -squareTrace, p * squareTrace, -p * p * p]
    }
    var frobeniusPolynomial: String { BridgePolynomial.text(frobeniusCoefficients, variable: "X") }
    var squarePolynomial: String { BridgePolynomial.text(squareCoefficients, variable: "X") }
    var eulerDenominator: String { BridgePolynomial.text(Array(squareCoefficients.reversed()), variable: "T", ascending: true) }

    var eulerAtTwo: String {
        let p = input.prime
        let numerator = p * p * p
        let denominator = numerator - p * squareTrace + squareTrace - 1
        let divisor = IntegerSearch.gcd(numerator, denominator)
        let a = numerator / divisor
        let b = denominator / divisor
        return b == 1 ? String(a) : "\(a)/\(b)"
    }

    var eigenvalues: [SpectrumPoint] {
        let real = Double(trace) / 2
        let imaginary = sqrt(Double(4 * input.prime - trace * trace)) / 2
        return [SpectrumPoint(real: real, imaginary: imaginary),
                SpectrumPoint(real: real, imaginary: -imaginary)]
    }

    var squareEigenvalues: [SpectrumPoint] {
        let root = eigenvalues[0]
        let real = root.real * root.real - root.imaginary * root.imaginary
        let imaginary = 2 * root.real * root.imaginary
        return [SpectrumPoint(real: real, imaginary: imaginary),
                SpectrumPoint(real: Double(input.prime), imaginary: 0),
                SpectrumPoint(real: real, imaginary: -imaginary)]
    }

    func nodeValue(_ stage: MathBridgeStage) -> String {
        switch stage {
        case .curve: "\(pointCount) points"
        case .frobenius: frobeniusPolynomial
        case .symmetricSquare: squarePolynomial
        case .eulerFactor: "At s = 2: \(eulerAtTwo)"
        }
    }

    var evidenceReport: String {
        [
            "MathProofBound — Math Bridge",
            "",
            "Curve over ℚ: \(input.equation).",
            "Prime p = \(input.prime). Discriminant Δ = \(input.discriminant), nonzero modulo p.",
            "Count over the residue field: \(points.count) affine points plus one point at infinity.",
            "N = \(pointCount), trace aₚ = p + 1 − N = \(trace).",
            "Frobenius polynomial: \(frobeniusPolynomial).",
            "",
            "The Frobenius roots α, β satisfy α + β = aₚ and αβ = p.",
            "The symmetric square has roots α², αβ, β².",
            "Their sum is aₚ² − p = \(squareTrace); their pairwise sum is p(aₚ² − p); their product is p³.",
            "Symmetric-square polynomial: \(squarePolynomial).",
            "",
            "Arithmetic normalization: set T = p⁻ˢ.",
            "Symmetric-square local Euler denominator: \(eulerDenominator).",
            "The local Euler factor is its reciprocal. At s = 2 it equals \(eulerAtTwo).",
            "",
            "Exact computations: modular squares and point counts, followed by integer polynomial identities.",
            "Global bridge status: source linked. This run checks a single local model. Applying a global statement requires the appropriate rank-two automorphic form, its local parameter match, and the normalization in the source.",
            "GLn guide (point counts): \(BridgeReferences.guide)#1-begin-with-equations-observed-at-different-primes",
            "GLn guide (Euler factors): \(BridgeReferences.guide)#4-l-functions-assemble-the-local-fingerprints",
            "Lean definition (isobaric symmetric power): \(BridgeReferences.symmetricPower)",
            "Lean assembly (functoriality): \(BridgeReferences.functoriality)",
        ].joined(separator: "\n") + "\n"
    }
}

enum BridgeReferences {
    private static let repo = "https://github.com/yepher/gln/blob/main/"
    static let guide = repo + "gln-for-dummies/understanding_gln.md"
    static let symmetricPower = repo + "Functoriality/Statements/AutomorphicForms/IsobaricSums/Statement.lean#L39-L42"
    static let functoriality = repo + "Results/Main.lean#L170-L172"
}

enum MathBridge {
    static func compute(_ input: CurveInput) -> MathBridgeResult {
        let p = input.prime
        var squareRoots = Array(repeating: [Int](), count: p)
        for y in 0..<p {
            squareRoots[y * y % p].append(y)
        }

        var points: [BridgePoint] = []
        for x in 0..<p {
            let remainder = (x * x * x + input.a * x + input.b) % p
            let rhs = (remainder + p) % p
            points.append(contentsOf: squareRoots[rhs].map { BridgePoint(x: x, y: $0) })
        }
        return MathBridgeResult(input: input, points: points)
    }
}

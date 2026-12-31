import Foundation

/// How a curve y² = (x − double)²(x − other) breaks modulo an odd prime.
/// With u = x − double it reads y² = u²(u + d), where d = double − other, so the slopes at the double point square to d.
enum CurveBreak: Equatable, Sendable {
    /// Both slopes, k and −k, exist modulo the prime.
    case split(slope: Int, square: Int)
    /// No number modulo the prime squares to d.
    case nonsplit(square: Int)
    /// All three roots meet, so there is one direction, not two.
    case cusp

    init(double: Int, other: Int, prime: Int) {
        let square = ((double - other) % prime + prime) % prime
        if square == 0 {
            self = .cusp
        } else if let slope = (1..<prime).first(where: { $0 * $0 % prime == square }) {
            self = .split(slope: slope, square: square)
        } else {
            self = .nonsplit(square: square)
        }
    }

    /// The curve’s number here, p + 1 − N.
    var value: Int {
        switch self {
        case .split: 1
        case .nonsplit: -1
        case .cusp: 0
        }
    }

    var name: String {
        switch self {
        case .split: "Split crossing"
        case .nonsplit: "Non-split crossing"
        case .cusp: "Cusp"
        }
    }

    /// The denominator of the curve’s local factor. At a smooth prime it has degree 2.
    var factor: String {
        switch self {
        case .split: "1 − T"
        case .nonsplit: "1 + T"
        case .cusp: "1"
        }
    }

    func explanation(at prime: Int) -> String {
        switch self {
        case .split(let slope, let square):
            "The curve crosses itself here. The two directions through the crossing have slopes \(slope) and −\(slope), because \(slope)² is \(square) modulo \(prime). Both exist on this clock, so the crossing is called split, and the curve’s number is 1."
        case .nonsplit(let square):
            "The curve crosses itself here, but the two directions would need a slope whose square is \(square), and no number modulo \(prime) has that square. The crossing is called non-split, and the curve’s number is −1."
        case .cusp:
            "All three roots land on the same spot, so the curve comes to a sharp point, called a cusp. The curve’s number is 0."
        }
    }
}

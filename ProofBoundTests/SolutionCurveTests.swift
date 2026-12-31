import XCTest

final class SolutionCurveTests: XCTestCase {
    private func curve(_ a: Int, _ b: Int) throws -> SolutionCurve { try XCTUnwrap(SolutionCurve(a: a, b: b)) }

    func testPrimesBreakTheCurveExactlyWhenTheyDivideTheSum() throws {
        for a in 1..<25 {
            for b in a..<25 where IntegerSearch.gcd(a, b) == 1 {
                let curve = try curve(a, b)
                for p in SolutionCurve.oddPrimes.prefix(12) {
                    let reduction = curve.reduction(at: p)
                    let divides = (a * b * (a + b)).isMultiple(of: p)
                    XCTAssertEqual(reduction.broken != nil, divides, "\(a), \(b), \(p)")
                    XCTAssertEqual(curve.brokenPrimes.contains(p), divides)
                    if let part = reduction.broken, let point = reduction.doublePoint {
                        XCTAssertTrue(curve.value(of: part).isMultiple(of: p))
                        XCTAssertTrue(reduction.points.contains(point))
                        // A double root: x − r divides the cubic twice.
                        let roots = [0, a % p, (p - b % p) % p]
                        XCTAssertEqual(roots.count { $0 == point.x }, 2, "\(a), \(b), \(p)")
                        XCTAssertEqual(abs(reduction.trace), 1)
                        XCTAssertEqual(reduction.kind?.value, reduction.trace)
                    } else {
                        XCTAssertTrue(reduction.pointCount.isMultiple(of: 4))
                        XCTAssertLessThan(reduction.trace * reduction.trace, 4 * p)
                    }
                }
            }
        }
    }

    /// Values from a separate Python calculation.
    func testKnownPointCounts() throws {
        let curve = try curve(5, 27)
        XCTAssertEqual(SolutionCurve.oddPrimes.prefix(10).map { curve.reduction(at: $0).trace }, [1, -1, -4, 0, 2, 6, -4, 0, -6, 8])
        XCTAssertEqual(curve.discriminantText, "2¹⁴ × 3⁶ × 5²")
        XCTAssertEqual(curve.brokenPrimes, [3, 5])
        XCTAssertEqual(curve.equation, "y² = x(x − 5)(x + 27)")
    }

    func testWaveMatches() throws {
        for (a, b, level, count) in [(1, 1, 32, 167), (1, 15, 15, 165), (80, 1, 15, 165), (16, 9, 15, 165)] {
            XCTAssertEqual(try curve(a, b).waveMatch(), .init(level: level, primeCount: count), "\(a) + \(b)")
        }
        for (a, b) in [(1, 80), (9, 16), (5, 27), (1, 8)] { XCTAssertNil(try curve(a, b).waveMatch(), "\(a) + \(b)") }
    }

    func testLargeAndInvalidSums() throws {
        let large = try curve(1, 999_999_936)
        XCTAssertEqual(large.brokenPrimes, large.factors.map(\.prime).filter { $0 != 2 })
        for p in [3, 997] { XCTAssertLessThanOrEqual(abs(large.reduction(at: p).trace), 2 * Int(Double(p).squareRoot()) + 1) }
        XCTAssertNil(SolutionCurve(a: 2, b: 4))
        XCTAssertNil(SolutionCurve(a: 0, b: 1))
        XCTAssertNil(SolutionCurve(a: -5, b: 27))
        XCTAssertNil(SolutionCurve(a: Int.max, b: 1))
    }

    func testReportStatesItsScope() throws {
        let matched = try curve(1, 15).evidenceReport(wave: nil)
        XCTAssertTrue(matched.contains("level 15 wave at all 165 primes"))
        XCTAssertTrue(matched.contains("The app does not prove it."))
        XCTAssertTrue(try curve(5, 27).evidenceReport(wave: nil).contains("\n3,3,1,breaks (divides b), split crossing\n"))
    }
}

import XCTest

final class CurveBreakTests: XCTestCase {
    private func result(_ a: Int, _ b: Int, _ p: Int) throws -> MathBridgeResult {
        MathBridge.compute(try CurveInput(aText: String(a), bText: String(b), primeText: String(p)))
    }

    /// The worked example in the gln guide.
    func testGuideExampleAt23() throws {
        let result = try result(-1, 1, 23)
        XCTAssertEqual(result.broken?.kind, .split(slope: 4, square: 16))
        XCTAssertEqual(result.broken?.point, BridgePoint(x: 13, y: 0))
        XCTAssertEqual(result.pointCount, 23)
        XCTAssertEqual(result.trace, 1)
        XCTAssertEqual(result.frobeniusPolynomial, "1 − T")
        XCTAssertEqual(CurveInput.example.brokenPrimes, [23])
        XCTAssertNil(MathBridge.compute(.example).broken)
        XCTAssertTrue(result.evidenceReport.contains("split crossing at (13, 0)"))
    }

    /// The kind comes from the slopes and the number from counting points, so this compares two separate calculations.
    func testKindPredictsTheCount() throws {
        var kinds: [String: Int] = [:]
        for p in [5, 7, 11, 13, 23, 31] {
            for a in -12...12 {
                for b in -12...12 where 4 * a * a * a + 27 * b * b != 0 {
                    let result = try result(a, b, p)
                    guard let broken = result.broken else {
                        XCTAssertFalse(result.input.discriminant.isMultiple(of: p))
                        XCTAssertLessThan(result.trace * result.trace, 4 * p)
                        continue
                    }
                    XCTAssertEqual(broken.kind.value, result.trace, "\(a), \(b), \(p)")
                    XCTAssertTrue(result.points.contains(broken.point))
                    XCTAssertEqual(broken.kind == .cusp, a.isMultiple(of: p) && b.isMultiple(of: p))
                    kinds[broken.kind.name, default: 0] += 1
                }
            }
        }
        XCTAssertEqual(kinds.count, 3)
    }

    func testCuspStopsBeforeTheSymmetricSquare() throws {
        let result = try result(5, 5, 5)
        XCTAssertEqual(result.broken?.kind, .cusp)
        XCTAssertEqual(result.trace, 0)
        XCTAssertEqual(result.eulerAtTwo, MathBridgeResult.notComputed)
        XCTAssertTrue(result.evidenceReport.contains(MathBridgeResult.cuspNote))
    }

    /// 625 = 5⁴ and 15,625 = 5⁶, so this is y² = x³ − x + 1 in disguise, which is smooth at 5.
    func testOversizedEquationIsNotCalledBroken() throws {
        XCTAssertThrowsError(try result(-625, 15_625, 5)) {
            XCTAssertTrue($0.localizedDescription.contains("A = -1 and B = 1"), $0.localizedDescription)
        }
        XCTAssertNoThrow(try result(-625, 15_625, 7))
    }
}

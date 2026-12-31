import XCTest

final class CurveWaveMatchTests: XCTestCase {
    /// Agreements for each curve (row) and wave (column), computed separately in Python.
    private let expected = [
        [165, 6, 6, 3, 4, 4],
        [6, 165, 13, 14, 7, 14],
        [6, 13, 165, 7, 13, 10],
        [3, 14, 7, 166, 42, 110],
        [4, 7, 13, 42, 166, 42],
        [4, 14, 10, 110, 42, 166],
    ]

    func testOnlyTheIntendedPairsMatch() {
        XCTAssertEqual(CurveWavePair.all.map(\.level), [11, 14, 15, 27, 32, 36])
        for (row, curve) in CurveWavePair.all.enumerated() {
            for (column, wave) in CurveWavePair.all.enumerated() {
                let comparison = CurveWaveComparison(curve: curve, wave: wave)
                XCTAssertEqual(comparison.matchCount, expected[row][column], "curve \(curve.level), wave \(wave.level)")
                XCTAssertEqual(comparison.matchesAll, curve == wave, "curve \(curve.level), wave \(wave.level)")
            }
        }
    }

    func testFirstCoefficientsAtLevel11() {
        // q − 2q² − q³ + 2q⁴ + q⁵ + 2q⁶ − 2q⁷ − 2q⁹ − 2q¹⁰ + q¹¹
        XCTAssertEqual(CurveWavePair.all[0].waveCoefficients(through: 11), [0, 1, -2, -1, 2, 1, 2, -2, 0, -2, -2, 1])
    }

    func testPrimesDividingALevelAreLeftOut() {
        let primes = CurveWaveComparison(curve: CurveWavePair.all[0], wave: CurveWavePair.all[1]).rows.map(\.prime)
        XCTAssertFalse(primes.contains(7))
        XCTAssertFalse(primes.contains(11))
        XCTAssertEqual(primes.first, 5)
        XCTAssertEqual(primes.last, 997)
    }

    func testReportScope() {
        let pairs = CurveWavePair.all
        XCTAssertTrue(CurveWaveComparison(curve: pairs[0], wave: pairs[0]).evidenceReport.contains("The app does not prove it."))
        XCTAssertTrue(CurveWaveComparison(curve: pairs[0], wave: pairs[1]).evidenceReport.contains("deliberate mismatch"))
    }

    func testMathBridgeExample() {
        // y² = x³ − x + 1 has 8 points modulo 5.
        let result = MathBridge.compute(.example)
        XCTAssertEqual(result.pointCount, 8)
        XCTAssertEqual(result.trace, -2)
        XCTAssertEqual(result.frobeniusCoefficients, [1, 2, 5])
    }
}

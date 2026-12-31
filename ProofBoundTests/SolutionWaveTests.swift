import XCTest

final class SolutionWaveTests: XCTestCase {
    private func wave(_ a: Int, _ b: Int) throws -> SolutionWave {
        try XCTUnwrap(SolutionWave(XCTUnwrap(SolutionCurve(a: a, b: b))))
    }

    /// The product formulas never mention the curve, so this checks every coefficient, including at 2 and broken primes.
    func testMatchesBuiltInFormulasExactly() throws {
        for (a, b, level) in [(1, 1, 32), (1, 15, 15), (80, 1, 15), (16, 9, 15)] {
            let wave = try wave(a, b)
            let formula = try XCTUnwrap(CurveWavePair.all.first { $0.level == level })
            XCTAssertEqual(wave.level, level)
            XCTAssertEqual(wave.coefficients, formula.waveCoefficients(through: wave.coefficients.count - 1), "\(a) + \(b)")
        }
    }

    /// Levels and prime-2 values that a separate Python search found by trying every candidate.
    func testLevels() throws {
        for (a, b, level, two) in [(5, 27, 30, -1), (1, 31, 62, 1), (3, 32, 210, -1), (1, 2, 96, 0), (1, 3, 24, 0), (1, 4, 80, 0), (1, 7, 56, 0),
                                   (1, 8, 48, 0), (3, 16, 57, 1), (5, 11, 55, 1), (1, 16, 272, 0), (1, 32, 528, 0), (125, 3, 30, -1)] {
            let wave = try wave(a, b)
            XCTAssertEqual(wave.level, level, "\(a) + \(b)")
            XCTAssertEqual(wave.coefficients[2], two, "\(a) + \(b)")
        }
    }

    func testEverySolutionPassesAndTheControlFails() throws {
        for primes in [[2, 3, 5], [2, 3, 7]] {
            for triple in try IntegerSearch.run(SearchParameters(primes: primes, cutoff: 200)).solutions {
                for (a, b) in [(triple.a, triple.b), (triple.b, triple.a)] {
                    let wave = try wave(a, b)
                    XCTAssertLessThan(wave.test.gap, 1e-9, "\(a) + \(b)")
                    XCTAssertGreaterThan(wave.changedTest.gap, 1e-4, "\(a) + \(b)")
                    XCTAssertFalse(wave.changedTest.passes)
                }
            }
        }
    }

    func testLargerAndTooLargeLevels() throws {
        XCTAssertLessThan(try wave(1, 4_374).test.gap, 1e-9)
        XCTAssertLessThan(try wave(101, 211).test.gap, 1e-9)
        XCTAssertNil(SolutionWave(try XCTUnwrap(SolutionCurve(a: 1, b: 999_999_936))))
        XCTAssertNil(SolutionWave(try XCTUnwrap(SolutionCurve(a: 499_999_993, b: 500_000_003))))
    }

    func testWordingClaimsOnlyEvidence() throws {
        let wave = try wave(5, 27)
        XCTAssertTrue(wave.seriesText.hasPrefix("q − q² + q³ + q⁴ − q⁵"), wave.seriesText)
        let report = try XCTUnwrap(SolutionCurve(a: 5, b: 27)).evidenceReport(wave: wave)
        XCTAssertTrue(report.contains("level 30, built from this curve’s point counts"))
        XCTAssertTrue(report.contains(SolutionWave.scope))
    }
}

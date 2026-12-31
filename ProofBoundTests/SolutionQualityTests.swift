import XCTest

final class SolutionQualityTests: XCTestCase {
    private func primeFactors(_ value: Int) -> Set<Int> {
        var rest = value, divisor = 2, found: Set<Int> = []
        while rest > 1 {
            if rest.isMultiple(of: divisor) {
                found.insert(divisor)
                rest /= divisor
            } else {
                divisor += 1
            }
        }
        return found
    }

    func testKnownScores() {
        let best = ScoredSolution(Triple(a: 3, b: 125), primes: [2, 3, 5])
        XCTAssertEqual(best.quality, 1.426565, accuracy: 1e-6)
        XCTAssertEqual(best.radicalPrimes, [2, 3, 5])
        XCTAssertEqual(ScoredSolution(Triple(a: 1, b: 8), primes: [2, 3]).quality, 1.226294, accuracy: 1e-6)
        XCTAssertEqual(ScoredSolution(Triple(a: 1, b: 4_374), primes: [2, 3, 5, 7]).quality, 1.567887, accuracy: 1e-6)
    }

    func testOnePlusOneIsExactlyOneAndNotAHit() {
        let solution = ScoredSolution(Triple(a: 1, b: 1), primes: [2, 3])
        XCTAssertEqual(solution.quality, 1)
        XCTAssertFalse(solution.isHit)
    }

    func testScoresMatchIndependentFactoring() throws {
        for primes in [[2, 3, 7], [2, 3, 5, 7, 11]] {
            let result = try IntegerSearch.run(SearchParameters(primes: primes, cutoff: 20_000))
            XCTAssertFalse(result.scored.isEmpty)
            for solution in result.scored {
                let factors = [solution.a, solution.b, solution.c].reduce(into: Set<Int>()) { $0.formUnion(primeFactors($1)) }
                XCTAssertEqual(solution.radicalPrimes, factors.sorted())
                XCTAssertEqual(solution.isHit, solution.c > factors.reduce(1, *), solution.equation)
            }
        }
    }

    func testSummaryAndReport() throws {
        let result = try IntegerSearch.run(SearchParameters(primes: [2, 3, 5], cutoff: 128))
        XCTAssertEqual(result.hitCount, 4)
        XCTAssertEqual(result.best?.triple, Triple(a: 3, b: 125))
        XCTAssertTrue(result.evidenceReport.contains("a,b,c,quality"))
        XCTAssertTrue(result.evidenceReport.contains("3,125,128,1.4266"))

        let empty = try IntegerSearch.run(SearchParameters(primes: [3, 5, 7], cutoff: 100))
        XCTAssertNil(empty.qualitySummary)
    }
}

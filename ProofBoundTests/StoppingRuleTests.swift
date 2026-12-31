import XCTest

final class StoppingRuleTests: XCTestCase {
    private func search(_ primes: [Int], _ cutoff: Int) throws -> SearchResult {
        try IntegerSearch.run(SearchParameters(primes: primes, cutoff: cutoff))
    }

    private func assertComplete(_ primes: [Int], _ cutoff: Int, count: Int, line: UInt = #line) throws {
        let result = try search(primes, cutoff)
        XCTAssertTrue(result.coverage.verifiesAll, "\(primes) should be verified", line: line)
        XCTAssertEqual(result.solutions.count, count, "\(primes)", line: line)
    }

    func testPublishedCounts() throws {
        try assertComplete([2, 3, 5], 128, count: 17)
        try assertComplete([2, 3, 5, 7], 4_375, count: 63)
        try assertComplete([2, 3, 5, 7, 11], 18_225, count: 190)
    }

    func testTwoPrimeRule() throws {
        try assertComplete([2, 3], 9, count: 4)
        try assertComplete([2, 31], 32, count: 2)
        try assertComplete([2, 23], 1_000, count: 1)
        try assertComplete([3, 5], 50, count: 0)
    }

    func testOnlyTwoHasOneSolution() throws {
        try assertComplete([2], 2, count: 1)
        try assertComplete([2], 100_000, count: 1)
    }

    func testOddPrimesHaveNoSolutions() throws {
        try assertComplete([3], 50, count: 0)
        try assertComplete([3, 5, 7], 100, count: 0)
        try assertComplete([3, 5, 7, 11, 13], 100_000, count: 0)
    }

    func testStoppingOneShortIsNotVerified() throws {
        for (primes, cutoff) in [([2, 3], 8), ([2, 3, 5], 127), ([2, 3, 5, 7], 4_374)] {
            guard case .belowStoppingCutoff = try search(primes, cutoff).coverage else {
                return XCTFail("\(primes) through \(cutoff) should be below the stopping cutoff")
            }
        }
    }

    func testConditionalCutoffNeverClaimsVerification() throws {
        for (primes, cutoff, count) in [([2, 3, 7], 1_764, 13), ([2, 5, 7], 4_900, 6)] {
            let result = try search(primes, cutoff)
            guard case .conditional(let bound) = result.coverage else {
                return XCTFail("\(primes) should be conditional")
            }
            XCTAssertEqual(bound.cutoff, cutoff)
            XCTAssertEqual(result.solutions.count, count)
            XCTAssertFalse(result.coverage.verifiesAll)
            XCTAssertFalse(result.headline.contains("all"))
            XCTAssertTrue(result.evidenceReport.contains("CONDITIONAL"))
            XCTAssertFalse(result.evidenceReport.contains("Coverage: all solutions"))

            guard case .belowStoppingCutoff = try search(primes, cutoff - 1).coverage else {
                return XCTFail("\(primes) one short should be below the conditional cutoff")
            }
        }
    }

    func testConditionalCutoffRecoversPublishedLists() throws {
        for (primes, count) in [([2, 3, 5], 17), ([2, 3, 5, 7], 63), ([2, 3, 5, 7, 11], 190)] {
            let product = primes.reduce(1, *)
            XCTAssertEqual(try search(primes, product * product).solutions.count, count)
        }
    }

    func testSolutionBeyondConditionalCutoffIsFlagged() {
        let result = SearchResult(parameters: SearchParameters(primes: [2, 3, 7], cutoff: 5_000),
                                  candidateCount: 0, solutions: [Triple(a: 1, b: 1_999)])
        guard case .boundMismatch = result.coverage else { return XCTFail("Expected a mismatch") }
    }

    func testMissingSolutionWithholdsVerification() throws {
        let full = try search([2, 3, 5], 128)
        let missing = SearchResult(parameters: full.parameters, candidateCount: full.candidateCount,
                                   solutions: Array(full.solutions.dropFirst()))
        guard case .boundMismatch = missing.coverage else { return XCTFail("Expected a mismatch") }
        XCTAssertFalse(missing.coverage.verifiesAll)
    }

    func testCutoffsTooLargeToUse() throws {
        let far = try search([2, 3, 5, 7, 11, 13, 17], 1_000)
        XCTAssertEqual(far.coverage.stoppingBound?.isWithinSearchLimit, false)
        XCTAssertEqual(try search([2, 999_961, 999_979, 999_983], 100).coverage, .bounded)
    }

    func testInputLimits() {
        XCTAssertNoThrow(try SearchParameters(primeInput: "2, 3", cutoffInput: "1000000000"))
        XCTAssertThrowsError(try SearchParameters(primeInput: "2, 3", cutoffInput: "1000000001"))
        XCTAssertThrowsError(try SearchParameters(primeInput: "2, 9", cutoffInput: "100"))
        XCTAssertThrowsError(try SearchParameters(primeInput: "", cutoffInput: "100"))
        XCTAssertEqual(try SearchParameters(primeInput: "5 2,3 2", cutoffInput: "9").primes, [2, 3, 5])
    }

    func testOversizedSearchIsRefused() {
        let primes = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97]
        XCTAssertThrowsError(try search(primes, 1_000_000_000)) { error in
            XCTAssertTrue(error is IntegerSearch.SearchError)
        }
    }

    func testComparisonFindsTheAddedSolution() throws {
        let comparison = try SearchComparison(search([2, 3, 5], 128), search([2, 3, 5], 127))
        XCTAssertEqual(comparison.added, [Triple(a: 3, b: 125)])
    }
}

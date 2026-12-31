import XCTest

final class SumCheckTests: XCTestCase {
    private let classic = SearchParameters(primes: [2, 3, 5], cutoff: 128)

    private func check(_ a: Int, _ b: Int, _ parameters: SearchParameters? = nil) throws -> SumCheck {
        try SumCheck(aText: String(a), bText: String(b), parameters: parameters ?? classic)
    }

    /// Every sum up to the cutoff gets the same answer as the search itself.
    func testAgreesWithTheSearch() throws {
        for parameters in [classic, SearchParameters(primes: [2, 3, 7], cutoff: 100), SearchParameters(primes: [3, 5], cutoff: 60)] {
            let found = Set(try IntegerSearch.run(parameters).solutions)
            for a in 1...(parameters.cutoff / 2) {
                for b in a...(parameters.cutoff - a) {
                    let check = try check(a, b, parameters)
                    XCTAssertEqual(check.verdict == .counts, found.contains(check.triple), check.equation)
                    XCTAssertEqual(check.verdict == .breaksRules, !check.reasons.isEmpty, check.equation)
                }
            }
        }
    }

    func testExplainsEachBrokenRule() throws {
        XCTAssertEqual(try check(6, 10).reasons, ["6 and 10 can both be divided by 2. Divide everything by 2 and you get 3 + 5 = 8, which counts."])
        XCTAssertEqual(try check(1, 12).reasons, ["13 is a prime that isn’t allowed."])
        XCTAssertEqual(try check(1, 77).reasons, ["77 is divisible by 7 and 11, which aren’t allowed primes.", "78 is divisible by 13, which isn’t an allowed prime."])
        XCTAssertEqual(try check(7, 7).reasons.count, 3)
    }

    func testOrderAndCutoff() throws {
        XCTAssertEqual(try check(27, 5).triple, Triple(a: 5, b: 27))
        XCTAssertEqual(try check(27, 5).factorizations, ["5", "3³", "2⁵"])
        XCTAssertEqual(try check(3, 125).verdict, .counts)
        XCTAssertEqual(try check(3, 125, SearchParameters(primes: [2, 3, 5], cutoff: 127)).verdict, .beyondCutoff)
    }

    func testInput() throws {
        XCTAssertEqual(try SumCheck(aText: " 1 ", bText: "4,374", parameters: classic).triple, Triple(a: 1, b: 4_374))
        XCTAssertNoThrow(try check(1, 999_999_999))
        for (a, b) in [("0", "1"), ("-5", "27"), ("2.5", "1"), ("x", "1"), ("1000000000", "1"), ("99999999999999999999", "1"), ("٣", "1"), (",", "1")] {
            XCTAssertThrowsError(try SumCheck(aText: a, bText: b, parameters: classic), "\(a) + \(b)")
        }
    }
}

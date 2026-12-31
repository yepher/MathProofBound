import XCTest

final class LeanExportTests: XCTestCase {
    private func export(_ primes: [Int], _ cutoff: Int) throws -> LeanExport {
        try LeanExport(IntegerSearch.run(SearchParameters(primes: primes, cutoff: cutoff)))
    }

    func testClaimsMatchCoverage() throws {
        for (primes, cutoff) in [([2], 2), ([2, 3], 9), ([2, 23], 2), ([2, 31], 32), ([3, 5], 50), ([3, 5, 7], 100)] {
            let proof = try export(primes, cutoff)
            XCTAssertEqual(proof.claim, .complete, "\(primes)")
            XCTAssertFalse(proof.text.contains("ASSUMPTION"), "\(primes)")
        }
        for (primes, cutoff) in [([2, 3, 5], 128), ([2, 3, 5, 7], 4_375), ([2, 3, 7], 1_764)] {
            let proof = try export(primes, cutoff)
            guard case .assuming = proof.claim else { return XCTFail("\(primes) must state an assumption") }
            XCTAssertTrue(proof.text.contains("ASSUMPTION"), "\(primes)")
            XCTAssertTrue(proof.text.contains("theorem complete_if_bounded"), "\(primes)")
            XCTAssertFalse(proof.text.contains("theorem complete {"), "\(primes)")
        }
        for (primes, cutoff) in [([2, 3], 8), ([2, 3, 5], 127), ([2, 3, 7], 1_763)] {
            let proof = try export(primes, cutoff)
            XCTAssertEqual(proof.claim, .searchedRange, "\(primes)")
            XCTAssertFalse(proof.text.contains("theorem complete {"), "\(primes)")
            XCTAssertFalse(proof.text.contains("complete_if_bounded"), "\(primes)")
        }
    }

    func testFilesUseNoShortcuts() throws {
        for (primes, cutoff) in [([2], 2), ([2, 3], 9), ([3, 5, 7], 100), ([2, 3, 5], 128), ([2, 3, 7], 1_764)] {
            let text = try export(primes, cutoff).text
            for shortcut in ["sorry", "native_decide", "\naxiom ", "\nimport "] {
                XCTAssertFalse(text.contains(shortcut), "\(primes) contains \(shortcut)")
            }
        }
    }

    func testOversizedExportIsRefused() throws {
        XCTAssertThrowsError(try export([2, 3, 5, 7, 11], 18_225)) { XCTAssertTrue($0 is LeanExport.ExportError) }
        XCTAssertNoThrow(try export([2, 3, 5, 7, 11], 5_000))
    }

    /// Runs only when the LEAN environment variable names a Lean executable. See the README.
    func testLeanAcceptsExports() throws {
        for (primes, cutoff) in [([2], 9), ([2, 3], 1_000), ([2, 23], 2), ([2, 31], 32), ([2, 999_983], 50), ([3, 5], 50),
                                 ([3, 5, 7], 100), ([2, 3, 5], 1_000_000), ([2, 3, 5, 7], 4_375), ([2, 3, 7], 1_764),
                                 ([2, 3, 5], 127)] {
            let (accepted, output) = try checkWithLean(export(primes, cutoff).text)
            XCTAssertTrue(accepted, "\(primes): \(output)")
            XCTAssertTrue(output.contains("depends on axioms"), "\(primes): \(output)")
            XCTAssertFalse(output.contains("sorryAx"), "\(primes): \(output)")
            XCTAssertFalse(output.contains("warning"), "\(primes): \(output)")
        }
    }

    func testLeanRejectsWrongLists() throws {
        let text = try export([2, 3, 5], 128).text
        for (name, original, replacement) in [
            ("missing solution", "(5, 27, 32),", ""),
            ("false solution", "(5, 27, 32)", "(5, 28, 33)"),
            ("missing number", " 27,", ""),
            ("limit too high", "def limit : Nat := 128", "def limit : Nat := 200"),
        ] {
            let changed = text.replacingOccurrences(of: original, with: replacement)
            XCTAssertNotEqual(changed, text, name)
            let accepted = try checkWithLean(changed).accepted
            XCTAssertFalse(accepted, name)
        }
        let two = try export([2, 31], 32).text
        let changed = two.replacingOccurrences(of: "def q : Nat := 31", with: "def q : Nat := 29")
        XCTAssertNotEqual(changed, two)
        let accepted = try checkWithLean(changed).accepted
        XCTAssertFalse(accepted, "wrong prime in the stopping rule")
    }

    private func checkWithLean(_ text: String) throws -> (accepted: Bool, output: String) {
        guard let lean = ProcessInfo.processInfo.environment["LEAN"] else {
            throw XCTSkip("Set TEST_RUNNER_LEAN to a Lean executable to check exported proofs.")
        }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).lean")
        try text.write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }

        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: lean)
        process.arguments = [file.path]
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus == 0, output)
    }
}

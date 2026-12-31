import XCTest

@MainActor
final class ChallengeTests: XCTestCase {
    /// The intended answer to every question. Options are read from the challenges, answers from the engine.
    private let expected: [String: [Int]] = [
        "first-sums": [1, 0, 1],
        "all-odd": [0, 0, 2],
        "no-help": [0, 0, 0],
        "one-short": [1, 2, 1],
        "keep-going": [0, 0, 2],
        "big-if": [1, 1, 0],
        "quiet": [2, 2, 1],
        "quality": [3, 0, 0],
        "meet-the-wave": [3, 1],
        "wrong-wave": [2, 2],
    ]

    func testEveryQuestionHasItsIntendedAnswer() throws {
        XCTAssertEqual(Set(Challenge.all.map(\.id)), Set(expected.keys))
        XCTAssertEqual(Challenge.all.count, expected.count)
        for challenge in Challenge.all {
            let outcome = try challenge.run()
            XCTAssertEqual(challenge.questions.map { $0.correctOption(for: outcome) }, expected[challenge.id]?.map(Optional.some), challenge.id)
            for question in challenge.questions {
                XCTAssertEqual(Set(question.options).count, question.options.count, "Repeated option in \(challenge.id)")
            }
        }
    }

    func testFactsQuotedInExplanations() throws {
        guard case .match(let impostor) = try challenge("wrong-wave").run(),
              case .match(let wave) = try challenge("meet-the-wave").run(),
              case .search(let quiet) = try challenge("quiet").run() else { return XCTFail("Wrong kind of outcome") }
        XCTAssertEqual(impostor.rows.count, 166)
        XCTAssertEqual(impostor.zeroMatchCount, 86)
        XCTAssertEqual(impostor.rows.count - impostor.matchCount, 56)
        XCTAssertEqual(wave.rows.count, 165)
        XCTAssertEqual(wave.curve.equation, "y² = x³ − 432x + 8208")
        XCTAssertEqual(impostor.curve.equation, "y² = x³ + 16")
        XCTAssertGreaterThan(try XCTUnwrap(quiet.coverage.stoppingBound?.cutoff), 260_000_000_000)
    }

    func testPlayingAChallengeRecordsTheBestScore() async throws {
        let suite = "challenge-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let model = ChallengeModel(progress: ChallengeProgress(defaults: defaults))
        model.submit()
        XCTAssertFalse(model.running, "Nothing should run without a prediction")

        try await play(model, [0, 0, 1])
        XCTAssertEqual(model.score, 2)
        XCTAssertEqual(model.progress.best["first-sums"], 2)

        model.restart()
        XCTAssertTrue(model.answers.isEmpty)
        XCTAssertNil(model.outcome)
        try await play(model, [1, 0, 1])
        XCTAssertEqual(model.progress.best["first-sums"], 3)

        model.restart()
        try await play(model, [0, 1, 0])
        XCTAssertEqual(model.score, 0)
        XCTAssertEqual(ChallengeProgress(defaults: defaults).best["first-sums"], 3, "A worse score must not replace the best")
        XCTAssertEqual(model.progress.finishedCount, 1)
    }

    func testChangingChallengeDiscardsARunningSearch() async throws {
        let suite = "challenge-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let model = ChallengeModel(progress: ChallengeProgress(defaults: defaults))
        model.open(try challenge("quiet"))
        model.choice = 0
        model.submit()
        model.open(try challenge("all-odd"))
        try await Task.sleep(for: .milliseconds(700))
        XCTAssertNil(model.outcome)
        XCTAssertTrue(model.answers.isEmpty)
        XCTAssertFalse(model.running)
    }

    private func challenge(_ id: String) throws -> Challenge {
        try XCTUnwrap(Challenge.all.first { $0.id == id })
    }

    private func play(_ model: ChallengeModel, _ choices: [Int]) async throws {
        for choice in choices {
            let answered = model.answers.count
            model.choice = choice
            model.submit()
            for _ in 0..<500 where model.answers.count == answered {
                try await Task.sleep(for: .milliseconds(10))
            }
            XCTAssertEqual(model.answers.count, answered + 1)
        }
        XCTAssertTrue(model.isFinished)
    }
}

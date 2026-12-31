import XCTest

@MainActor
final class SharedChallengeTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite = ""

    override func setUp() async throws {
        suite = "shared-challenge-tests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    private func sample(primes: [Int] = [2, 3, 5], cutoff: Int = 128) -> SharedChallenge {
        SharedChallenge(title: "Sample", author: "A teacher", introduction: "Find the sums.", primes: primes, cutoff: cutoff,
                        question: .init(prompt: "Why?", options: ["One", "Two"], correct: 1, explanation: "Because."))
    }

    func testFileRoundTrip() throws {
        let original = sample()
        XCTAssertEqual(try SharedChallenge(fileData: Data(original.fileText().utf8)), original)
    }

    func testAnswersAreComputedNotRead() throws {
        for (primes, cutoff, count, verdict) in [([2, 3, 5], 128, 17, StoppingVerdict.complete), ([2, 3, 5], 127, 16, .open),
                                                 ([3, 5, 7], 100, 0, .complete), ([2, 3, 7], 1_764, 13, .conditional),
                                                 ([2], 50, 1, .complete)] {
            let challenge = try PreparedChallenge.make(sample(primes: primes, cutoff: cutoff)).challenge.challenge
            let outcome = try challenge.run()
            let right = try challenge.questions.map { try XCTUnwrap($0.correctOption(for: outcome)) }
            XCTAssertEqual(challenge.questions[0].options[right[0]], count.formatted(), "\(primes)")
            XCTAssertEqual(right[1], verdict.rawValue, "\(primes)")
            XCTAssertEqual(right[2], 1)
            for question in challenge.questions { XCTAssertFalse(question.explanation(for: outcome).isEmpty) }
        }
    }

    func testCountOptionsAlwaysIncludeTheAnswerOnce() {
        for count in [0, 1, 2, 3, 4, 5, 17, 63, 1_368, 90_000] {
            for seed in UInt8(0)...7 {
                let options = PreparedChallenge.countOptions(around: count, seed: seed)
                XCTAssertEqual(options.count, 4)
                XCTAssertEqual(Set(options).count, 4, "\(options)")
                XCTAssertEqual(options, options.sorted())
                XCTAssertTrue(options.contains(count) && options.allSatisfy { $0 >= 0 }, "\(options)")
            }
        }
        XCTAssertEqual(Set((UInt8(0)...3).map { PreparedChallenge.countOptions(around: 17, seed: $0).firstIndex(of: 17) }).count, 4)
    }

    func testBadFilesAreRefused() throws {
        func problem(_ text: String) -> SharedChallenge.Problem? {
            do { _ = try SharedChallenge(fileData: Data(text.utf8)); return nil } catch { return error as? SharedChallenge.Problem }
        }
        let good = try sample().fileText()
        XCTAssertNil(problem(good))
        XCTAssertEqual(problem(""), .unreadable)
        XCTAssertEqual(problem("not a challenge"), .unreadable)
        XCTAssertEqual(problem(#"{"format": 1}"#), .unreadable)
        XCTAssertEqual(problem(#"{"format": 2}"#), .newerFormat)
        XCTAssertEqual(problem(good + String(repeating: " ", count: SharedChallenge.maximumFileSize)), .unreadable)
        XCTAssertEqual(problem(good.replacingOccurrences(of: "\"correct\" : 1", with: "\"correct\" : 7")), .options)
        XCTAssertEqual(problem(good.replacingOccurrences(of: "\"Two\"", with: "\"One\"")), .options)
        XCTAssertEqual(problem(good.replacingOccurrences(of: "\"Sample\"", with: "\"  \"")), .missing("title"))

        for (primes, cutoff) in [([2, 4], 128), ([], 128), ([-3], 128), ([2, 3], 1), ([2, 3], Int.max)] {
            XCTAssertThrowsError(try SharedChallenge(fileData: Data(sample(primes: primes, cutoff: cutoff).fileText().utf8)))
        }
        XCTAssertThrowsError(try PreparedChallenge.make(sample(primes: [2, 3, 5, 7, 11, 13, 17, 19, 23], cutoff: 1_000_000_000))) {
            XCTAssertEqual($0 as? SharedChallenge.Problem, .tooManyNumbers)
        }
    }

    func testLibraryKeepsReplacesAndRemoves() throws {
        let library = ChallengeLibrary(defaults: defaults)
        var definition = sample()
        library.save(try PreparedChallenge.make(definition).challenge)
        definition.title = "Renamed"
        library.save(try PreparedChallenge.make(definition).challenge)
        XCTAssertEqual(ChallengeLibrary(defaults: defaults).items.map(\.definition.title), ["Renamed"])
        library.remove(library.items[0])
        XCTAssertTrue(ChallengeLibrary(defaults: defaults).items.isEmpty)
    }

    func testOpeningFilesAndHandingInAnswers() async throws {
        let model = ChallengeModel(progress: ChallengeProgress(defaults: defaults))
        let desk = ChallengeDesk(model: model, library: ChallengeLibrary(defaults: defaults))
        var definition = sample()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(suite).mathchallenge")
        defer { try? FileManager.default.removeItem(at: file) }

        func open() async throws {
            try definition.fileText().write(to: file, atomically: true, encoding: .utf8)
            desk.open(file)
            for _ in 0..<500 where desk.opening { try await Task.sleep(for: .milliseconds(10)) }
            XCTAssertNil(desk.issue)
        }

        try await open()
        XCTAssertEqual(model.challenge.title, "Sample")
        XCTAssertNil(model.answerReport(name: "Student"), "Nothing to hand in yet")

        let count = try XCTUnwrap(model.challenge.questions[0].options.firstIndex(of: "17"))
        for choice in [count, StoppingVerdict.open.rawValue, 1] {
            let answered = model.answers.count
            model.choice = choice
            model.submit()
            for _ in 0..<500 where model.answers.count == answered { try await Task.sleep(for: .milliseconds(10)) }
        }
        model.ownWords = "It is proved."
        let report = try XCTUnwrap(model.answerReport(name: " Student "))
        for line in ["Challenge: Sample (by A teacher)", "Name: Student", "Score: 2 of 3", "Attempt: 1 on this Mac",
                     "   Answer: 17", "   Not correct. The answer is: Yes. This is every solution.", "It is proved."] {
            XCTAssertTrue(report.contains(line + "\n"), "Missing: \(line)\n\(report)")
        }

        try await open()
        XCTAssertNil(desk.replacement)
        XCTAssertTrue(model.isFinished, "Opening the same file again must keep the answers")

        definition.title = "Second version"
        try await open()
        XCTAssertEqual(desk.library.items.map(\.definition.title), ["Sample"], "A different version must not replace without asking")
        desk.save(try XCTUnwrap(desk.replacement))
        XCTAssertEqual(desk.library.items.map(\.definition.title), ["Second version"])
        XCTAssertNil(model.progress.best[model.challenge.id])
        XCTAssertTrue(model.answers.isEmpty)
    }

    func testEditorBuildsAChallenge() async throws {
        let draft = ChallengeDraft()
        XCTAssertThrowsError(try draft.definition())
        draft.title = "Mine"
        draft.introduction = "Look for sums."
        draft.asksQuestion = true
        draft.prompt = "Why?"
        draft.explanation = "Because."
        draft.options[0].text = "First"
        draft.options[2].text = "Third"
        XCTAssertThrowsError(try draft.definition(), "The correct answer must be marked")
        draft.correct = draft.options[2].id
        let definition = try draft.definition()
        XCTAssertEqual(definition.question?.options, ["First", "Third"])
        XCTAssertEqual(definition.question?.correct, 1)
        XCTAssertEqual(try ChallengeDraft(definition).definition(), definition)

        draft.showAnswers()
        for _ in 0..<500 where draft.working { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(draft.answers?.solutions.count, 17)
        draft.cutoff = "127"
        XCTAssertNil(draft.answers, "Changed inputs must clear old answers")
    }
}

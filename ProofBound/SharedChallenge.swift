import Foundation
import UniformTypeIdentifiers

extension UTType {
    /// Declared in Info.plist, so double-clicking a file opens the app.
    static let challenge = UTType(exportedAs: "com.yepher.mathproofbound.challenge", conformingTo: .json)
}

/// A challenge someone wrote, as stored in a file. It holds no sums, counts, or verdicts. The app computes those.
struct SharedChallenge: Codable, Equatable, Identifiable, Sendable {
    struct OwnQuestion: Codable, Equatable, Sendable {
        var prompt: String
        var options: [String]
        /// Chosen by the author. The app cannot check it.
        var correct: Int
        var explanation: String
    }

    static let currentFormat = 1
    static let fileExtension = "mathchallenge"
    static let maximumFileSize = 100_000
    /// Keeps the search quick on a classroom Mac.
    static let maximumNumbers = 10_000
    static let maximumOptions = 4

    var format = currentFormat
    var id = UUID()
    var title: String
    var author: String
    var introduction: String
    var primes: [Int]
    var cutoff: Int
    var question: OwnQuestion?

    enum Problem: LocalizedError, Equatable {
        case unreadable, newerFormat, missing(String), tooLong(String), options, tooManyNumbers

        var errorDescription: String? {
            switch self {
            case .unreadable: "This isn’t a MathProofBound challenge file, or it is damaged."
            case .newerFormat: "This challenge was made with a newer version of MathProofBound. Update the app to open it."
            case .missing(let field): "Fill in the \(field)."
            case .tooLong(let field): "The \(field) is too long."
            case .options: "Give your question two to four different answers, and mark the correct one."
            case .tooManyNumbers: "This search is too large for a shared challenge. Use fewer primes or a lower limit."
            }
        }
    }

    init(id: UUID = UUID(), title: String, author: String, introduction: String,
         primes: [Int], cutoff: Int, question: OwnQuestion?) {
        self.id = id
        self.title = title
        self.author = author
        self.introduction = introduction
        self.primes = primes
        self.cutoff = cutoff
        self.question = question
    }

    init(fileData: Data) throws {
        struct Header: Decodable { let format: Int }

        guard fileData.count <= Self.maximumFileSize,
              let header = try? JSONDecoder().decode(Header.self, from: fileData) else { throw Problem.unreadable }
        guard header.format <= Self.currentFormat else { throw Problem.newerFormat }
        guard let decoded = try? JSONDecoder().decode(Self.self, from: fileData) else { throw Problem.unreadable }
        self = try decoded.validated()
    }

    init(contentsOf url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        // One byte past the limit is enough to tell that a file is too large.
        try self.init(fileData: file.read(upToCount: Self.maximumFileSize + 1) ?? Data())
    }

    func fileText() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(self), as: UTF8.self) + "\n"
    }

    var filename: String { title.safeFilename }

    /// Trims the text and applies the same rules to files and to the editor.
    func validated() throws -> Self {
        func text(_ value: String, _ name: String, limit: Int, required: Bool = true) throws -> String {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if required, trimmed.isEmpty { throw Problem.missing(name) }
            if trimmed.count > limit { throw Problem.tooLong(name) }
            return trimmed
        }

        var result = self
        result.format = Self.currentFormat
        result.title = try text(title, "title", limit: 80)
        result.author = try text(author, "author name", limit: 80, required: false)
        result.introduction = try text(introduction, "introduction", limit: 1_000)
        let parameters = try SearchParameters(primeInput: primes.map(String.init).joined(separator: ","),
                                              cutoffInput: String(cutoff))
        result.primes = parameters.primes
        if let question {
            let options = try question.options.map { try text($0, "answer", limit: 300) }
            guard (2...Self.maximumOptions).contains(options.count), Set(options).count == options.count,
                  options.indices.contains(question.correct) else { throw Problem.options }
            result.question = OwnQuestion(
                prompt: try text(question.prompt, "question", limit: 300), options: options, correct: question.correct,
                explanation: try text(question.explanation, "explanation", limit: 1_000))
        }
        return result
    }
}

extension Challenge {
    var filename: String { title.safeFilename }
}

private extension String {
    var safeFilename: String {
        let name = map { "/:\\".contains($0) || $0.isNewline ? "-" : String($0) }.joined()
        return name.hasPrefix(".") ? "Challenge" + name : name
    }
}

/// A validated challenge with the count computed on this Mac, which the answer choices are built around.
struct PreparedChallenge: Codable, Equatable, Identifiable, Sendable {
    let definition: SharedChallenge
    let solutionCount: Int

    var id: UUID { definition.id }

    /// Runs the search, so call it away from the main thread.
    static func make(_ definition: SharedChallenge) throws -> (challenge: Self, result: SearchResult) {
        let definition = try definition.validated()
        let parameters = SearchParameters(primes: definition.primes, cutoff: definition.cutoff)
        guard try IntegerSearch.allowedIntegers(parameters, maximum: SharedChallenge.maximumNumbers) != nil else {
            throw SharedChallenge.Problem.tooManyNumbers
        }
        let result = try IntegerSearch.run(parameters)
        return (Self(definition: definition, solutionCount: result.solutions.count), result)
    }

    /// Runs the search in the background and stops it if the calling task is cancelled.
    static func prepare(_ definition: SharedChallenge) async throws -> (challenge: Self, result: SearchResult) {
        let work = Task.detached(priority: .userInitiated) { try make(definition) }
        return try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
    }

    /// The real count and three wrong ones in ascending order. Its position varies between challenges.
    static func countOptions(around count: Int, seed: UInt8) -> [Int] {
        var lower: [Int] = []
        var value = count
        while lower.count < Int(seed % 4), value > 0 {
            value = value > 3 ? value * 2 / 5 : value - 1
            lower.append(value)
        }
        var upper: [Int] = []
        value = count
        while lower.count + upper.count < 3 {
            value = value * 5 / 2 + 2
            upper.append(value)
        }
        return lower.reversed() + [count] + upper
    }

    var challenge: Challenge {
        var questions = [
            ChallengeQuestion(prompt: "How many sums are there with a total up to \(definition.cutoff.formatted())?",
                              kind: .solutionCount(Self.countOptions(around: solutionCount, seed: definition.id.uuid.0)),
                              explanation: nil),
            ChallengeQuestion(prompt: "Can you stop searching here?", kind: .verdict, explanation: nil),
        ]
        if let own = definition.question {
            questions.append(ChallengeQuestion(prompt: own.prompt, kind: .reason(own.options, correct: own.correct),
                                               explanation: own.explanation))
        }
        return Challenge(id: definition.id.uuidString, title: definition.title, level: .added,
                         task: .search(primes: definition.primes, cutoff: definition.cutoff),
                         introduction: definition.introduction, questions: questions,
                         author: definition.author.isEmpty ? nil : definition.author)
    }
}

/// The challenges written or opened on this Mac.
@MainActor
final class ChallengeLibrary: ObservableObject {
    @Published private(set) var items: [PreparedChallenge] = []

    private static let key = "added-challenges"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([PreparedChallenge].self, from: data) {
            items = decoded.filter { (try? $0.definition.validated()) != nil }
        }
    }

    func item(for challenge: Challenge) -> PreparedChallenge? {
        items.first { $0.id.uuidString == challenge.id }
    }

    /// Replaces an earlier version of the same challenge.
    func save(_ item: PreparedChallenge) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index] = item
        } else {
            items.append(item)
        }
        persist()
    }

    func remove(_ item: PreparedChallenge) {
        items.removeAll { $0.id == item.id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) { defaults.set(data, forKey: Self.key) }
    }
}

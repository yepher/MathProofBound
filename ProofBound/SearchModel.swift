import SwiftUI

struct SearchPreset: Identifiable, Equatable {
    let id: String
    let name: String
    let primes: String
    let cutoff: String
    let icon: String

    static let examples = [
        SearchPreset(id: "235", name: "Classic example", primes: "2, 3, 5", cutoff: "128", icon: "square.grid.2x2"),
        SearchPreset(id: "23", name: "Two primes", primes: "2, 3", cutoff: "9", icon: "circle.grid.2x2"),
        SearchPreset(id: "231", name: "Derived cutoff", primes: "2, 31", cutoff: "32", icon: "function"),
        SearchPreset(id: "357", name: "Odd primes only", primes: "3, 5, 7", cutoff: "100", icon: "nosign"),
        SearchPreset(id: "237", name: "Conditional cutoff", primes: "2, 3, 7", cutoff: "1764", icon: "questionmark.circle"),
        SearchPreset(id: "2357", name: "Four primes", primes: "2, 3, 5, 7", cutoff: "4375", icon: "square.stack.3d.up"),
        SearchPreset(id: "235711", name: "Five primes", primes: "2, 3, 5, 7, 11", cutoff: "18225", icon: "list.number"),
    ]
}

@MainActor
final class SearchModel: ObservableObject {
    @Published var primeInput = "2, 3, 5" {
        didSet { if primeInput != oldValue { issue = nil } }
    }
    @Published var cutoffInput = SearchPreset.examples[0].cutoff {
        didSet { if cutoffInput != oldValue { issue = nil } }
    }
    @Published private(set) var result: SearchResult?
    @Published private(set) var issue: String?
    @Published private(set) var inProgress = false
    @Published var selection: Triple?

    private var work: Task<SearchResult, Error>?
    private var runID = UUID()

    var activePreset: String? {
        SearchPreset.examples.first { $0.primes == primeInput && $0.cutoff == cutoffInput }?.id
    }

    var hasUnrunChanges: Bool {
        guard let result else { return false }
        let parameters = try? SearchParameters(primeInput: primeInput, cutoffInput: cutoffInput)
        return parameters != result.parameters
    }

    func choose(_ preset: SearchPreset) {
        primeInput = preset.primes
        cutoffInput = preset.cutoff
        if result == nil || hasUnrunChanges { run() }
    }

    func reopen(_ parameters: SearchParameters) {
        guard !inProgress else { return }
        primeInput = parameters.primes.map(String.init).joined(separator: ", ")
        cutoffInput = String(parameters.cutoff)
        if result == nil || hasUnrunChanges { run() }
    }

    func runToStoppingCutoff() {
        guard !inProgress, !hasUnrunChanges,
              let result, case .belowStoppingCutoff(let bound) = result.coverage,
              bound.isWithinSearchLimit else { return }
        cutoffInput = String(bound.cutoff)
        run()
    }

    func run() {
        guard !inProgress else { return }
        let parameters: SearchParameters
        do {
            parameters = try SearchParameters(primeInput: primeInput, cutoffInput: cutoffInput)
        } catch {
            issue = error.localizedDescription
            return
        }

        issue = nil
        inProgress = true
        let id = UUID()
        runID = id
        let task = Task.detached(priority: .userInitiated) { try IntegerSearch.run(parameters) }
        work = task

        Task {
            do {
                let value = try await task.value
                guard runID == id else { return }
                result = value
                selection = value.solutions.first { $0.a == 5 && $0.b == 27 } ?? value.solutions.first
            } catch is CancellationError {
                // Keep the most recent completed result available.
            } catch {
                guard runID == id else { return }
                issue = error.localizedDescription
            }

            guard runID == id else { return }
            work = nil
            inProgress = false
        }
    }

    func cancel() {
        runID = UUID()
        work?.cancel()
        work = nil
        inProgress = false
    }
}

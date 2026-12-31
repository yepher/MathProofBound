import SwiftUI

struct ComparisonLaunch: Identifiable, Sendable {
    let id = UUID()
    let reference: SearchParameters
    let referenceResult: SearchResult?
    let initialCutoff: Int
    let runOnOpen: Bool

    init(result: SearchResult) {
        reference = result.parameters
        referenceResult = result
        let current = result.parameters.cutoff
        if let bound = result.coverage.stoppingBound, bound.cutoff != current, bound.isWithinSearchLimit {
            initialCutoff = bound.cutoff
        } else {
            initialCutoff = current > 2 ? current - 1 : current + 1
        }
        runOnOpen = false
    }

    init(reference: SearchParameters, other: SearchParameters) {
        self.reference = reference
        referenceResult = nil
        initialCutoff = other.cutoff
        runOnOpen = true
    }
}

@MainActor
final class ComparisonModel: ObservableObject {
    @Published var otherCutoff: String {
        didSet { if otherCutoff != oldValue { issue = nil } }
    }
    @Published private(set) var comparison: SearchComparison?
    @Published private(set) var issue: String?
    @Published private(set) var inProgress = false

    let launch: ComparisonLaunch
    private var work: Task<SearchComparison, Error>?
    private var runID = UUID()

    init(launch: ComparisonLaunch) {
        self.launch = launch
        otherCutoff = String(launch.initialCutoff)
    }

    var primeText: String {
        launch.reference.primes.map(String.init).joined(separator: ", ")
    }

    var hasUnrunChanges: Bool {
        guard let comparison else { return false }
        let current = Int(otherCutoff.trimmingCharacters(in: .whitespacesAndNewlines))
        let lower = comparison.lower.parameters.cutoff
        let expectedOther = lower == launch.reference.cutoff ? comparison.higher.parameters.cutoff : lower
        return current != expectedOther
    }

    func run() {
        guard !inProgress else { return }
        let other: SearchParameters
        do {
            other = try SearchParameters(primeInput: primeText, cutoffInput: otherCutoff)
            guard other.cutoff != launch.reference.cutoff else { throw SearchComparison.InputError.sameCutoff }
        } catch {
            issue = error.localizedDescription
            return
        }

        issue = nil
        inProgress = true
        let id = UUID()
        runID = id
        let launch = launch
        let job = Task.detached(priority: .userInitiated) {
            let first = try launch.referenceResult ?? IntegerSearch.run(launch.reference)
            let second = try IntegerSearch.run(other)
            return try SearchComparison(first, second)
        }
        work = job

        Task {
            do {
                let result = try await job.value
                if runID == id { comparison = result }
            } catch is CancellationError {
                // Retain the most recent completed comparison.
            } catch {
                if runID == id { issue = error.localizedDescription }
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

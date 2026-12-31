import Foundation
import Combine

struct SavedWork: Codable, Equatable, Identifiable {
    var id: String { ([primeText] + cutoffs.map(String.init)).joined(separator: ":") }
    var primeText: String { primes.map(String.init).joined(separator: ", ") }
    var title: String {
        let ranges = cutoffs.map { $0.formatted() }
        return ranges.count == 1 ? "\(primeText) · c ≤ \(ranges[0])"
            : "\(primeText) · \(ranges.joined(separator: " vs "))"
    }
    var isComparison: Bool { cutoffs.count == 2 }

    let primes: [Int]
    let cutoffs: [Int]

    init(search: SearchParameters) {
        primes = search.primes
        cutoffs = [search.cutoff]
    }

    init(comparison: SearchComparison) {
        primes = comparison.lower.parameters.primes
        cutoffs = [comparison.lower.parameters.cutoff, comparison.higher.parameters.cutoff]
    }

    func validatedParameters() -> [SearchParameters]? {
        guard (1...2).contains(cutoffs.count), Set(cutoffs).count == cutoffs.count else { return nil }
        let valid = cutoffs.sorted().compactMap {
            try? SearchParameters(primeInput: primeText, cutoffInput: String($0))
        }
        return valid.count == cutoffs.count ? valid : nil
    }
}

@MainActor
final class SavedWorkStore: ObservableObject {
    @Published private(set) var items: [SavedWork] = []
    private let defaults: UserDefaults
    private static let key = "savedMathProofBoundWork"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([SavedWork].self, from: data) {
            var ids: Set<String> = []
            items = decoded.filter { $0.validatedParameters() != nil && ids.insert($0.id).inserted }
        }
    }

    func contains(_ work: SavedWork) -> Bool {
        items.contains { $0.id == work.id }
    }

    func save(_ work: SavedWork) {
        guard !contains(work) else { return }
        items.insert(work, at: 0)
        persist()
    }

    func remove(_ work: SavedWork) {
        items.removeAll { $0.id == work.id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: Self.key)
        }
    }
}

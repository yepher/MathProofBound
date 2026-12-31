import SwiftUI

/// Says whether a typed sum follows the search rules, and if not, every rule it breaks.
struct SumCheck: Equatable, Sendable {
    enum Verdict: Equatable, Sendable {
        case counts
        /// Follows both rules, but c is larger than the search’s maximum.
        case beyondCutoff
        case breaksRules
    }

    enum InputError: LocalizedError {
        case invalidNumber(String)
        case tooLarge

        var errorDescription: String? {
            switch self {
            case .invalidNumber(let text): "“\(text)” must be a whole number, 1 or more."
            case .tooLarge: "The total can be at most \(SearchParameters.maximumCutoff.formatted())."
            }
        }
    }

    /// Smaller number first, as the search lists it.
    let triple: Triple
    let parameters: SearchParameters
    let verdict: Verdict
    let reasons: [String]
    /// The factorizations of a, b, and c.
    let factorizations: [String]

    init(aText: String, bText: String, parameters: SearchParameters) throws {
        let first = try Self.number(aText)
        let second = try Self.number(bText)
        let limit = SearchParameters.maximumCutoff
        guard first <= limit, second <= limit - first else { throw InputError.tooLarge }
        self.init(Triple(a: min(first, second), b: max(first, second)), parameters: parameters)
    }

    private init(_ triple: Triple, parameters: SearchParameters) {
        self.triple = triple
        self.parameters = parameters
        let values = [triple.a, triple.b, triple.c]
        let divisors = values.map(IntegerSearch.primeDivisors)
        factorizations = zip(values, divisors).map { IntegerSearch.factors($0, in: $1) }

        var reasons: [String] = []
        let shared = IntegerSearch.gcd(triple.a, triple.b)
        if shared > 1 {
            let reduced = SumCheck(Triple(a: triple.a / shared, b: triple.b / shared), parameters: parameters)
            let outcome = switch reduced.verdict {
            case .counts: "which counts"
            case .beyondCutoff: "which follows the rules but is above your maximum"
            case .breaksRules: "which doesn’t count either"
            }
            reasons.append("\(triple.a.formatted()) and \(triple.b.formatted()) can both be divided by \(shared.formatted()). Divide everything by \(shared.formatted()) and you get \(reduced.equation), \(outcome).")
        }
        for (value, primes) in zip(values, divisors) {
            let outside = primes.filter { !parameters.primes.contains($0) }
            guard !outside.isEmpty else { continue }
            let list = outside.map { $0.formatted() }.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
            let ending = outside.count == 1 ? "which isn’t an allowed prime" : "which aren’t allowed primes"
            // A sum like 7 + 7 = 14 would otherwise repeat the same line.
            let reason = outside == [value] ? "\(value.formatted()) is a prime that isn’t allowed." : "\(value.formatted()) is divisible by \(list), \(ending)."
            if !reasons.contains(reason) { reasons.append(reason) }
        }
        self.reasons = reasons
        verdict = !reasons.isEmpty ? .breaksRules : triple.c > parameters.cutoff ? .beyondCutoff : .counts
    }

    var equation: String { "\(triple.a.formatted()) + \(triple.b.formatted()) = \(triple.c.formatted())" }

    var headline: String {
        switch verdict {
        case .counts: "Yes, it counts"
        case .beyondCutoff: "It follows the rules, but it’s above your maximum"
        case .breaksRules: "No, it doesn’t count"
        }
    }

    var explanation: [String] {
        switch verdict {
        case .counts:
            ["Only allowed primes divide the three numbers, and a and b share no prime factor."]
        case .beyondCutoff:
            ["The search stops at \(parameters.cutoff.formatted()), so it won’t list this sum. Raise Maximum c to at least \(triple.c.formatted()) to include it."]
        case .breaksRules:
            reasons
        }
    }

    private static func number(_ text: String) throws -> Int {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.replacingOccurrences(of: ",", with: "")
        guard !digits.isEmpty, digits.allSatisfy(\.isNumber) else { throw InputError.invalidNumber(trimmed) }
        // Only a number too long for Int can fail here.
        guard let value = Int(digits) else {
            throw digits.allSatisfy({ $0.isASCII }) ? InputError.tooLarge : InputError.invalidNumber(trimmed)
        }
        guard value > 0 else { throw InputError.invalidNumber(trimmed) }
        return value
    }
}

struct SumCheckView: View {
    @ObservedObject var model: SearchModel
    @State private var a = ""
    @State private var b = ""
    @FocusState private var focusedOnA: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow

    init(model: SearchModel, a: String = "", b: String = "") {
        self.model = model
        _a = State(initialValue: a)
        _b = State(initialValue: b)
    }

    private var isBlank: Bool {
        [a, b].contains { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private var outcome: Result<SumCheck, Error> {
        Result {
            try SumCheck(aText: a, bText: b,
                         parameters: SearchParameters(primeInput: model.primeInput, cutoffInput: model.cutoffInput))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Check my sum")
                .font(.system(size: 15, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                field("First number", prompt: "5", text: $a).focused($focusedOnA)
                Text("+").accessibilityLabel("plus")
                field("Second number", prompt: "27", text: $b)
            }
            .font(.system(size: 17, design: .monospaced))
            if isBlank {
                paragraph("Type two numbers to see whether their sum belongs in this search, and why.")
            } else {
                switch outcome {
                case .success(let check): verdict(check)
                case .failure(let error):
                    Label(error.localizedDescription, systemImage: "exclamationmark.circle")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.warning)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Divider()
            paragraph("Uses your allowed primes, \(model.primeInput), and maximum c, \(model.cutoffInput).")
        }
        .padding(16)
        .frame(width: 350, alignment: .leading)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
        .onAppear { focusedOnA = true }
    }

    @ViewBuilder
    private func verdict(_ check: SumCheck) -> some View {
        Text(check.equation)
            .font(.system(size: 23, weight: .medium, design: .serif))
            .textSelection(.enabled)
        Label(check.headline, systemImage: check.verdict == .counts ? "checkmark.circle.fill"
              : check.verdict == .beyondCutoff ? "arrow.up.circle" : "xmark.circle")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(check.verdict == .counts ? Palette.success : Palette.warning)
            .fixedSize(horizontal: false, vertical: true)
        ForEach(check.explanation, id: \.self) { paragraph($0) }
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
            ForEach(Array(zip(["a", "b", "c"], check.factorizations)), id: \.0) { name, factors in
                GridRow {
                    Text("\(name) factors").foregroundStyle(Palette.muted)
                    Text(factors).font(.system(size: 12, weight: .medium, design: .monospaced))
                }
            }
        }
        .font(.system(size: 12))
        if check.verdict != .breaksRules {
            HStack {
                if let result = model.result, !model.hasUnrunChanges, result.solutions.contains(check.triple) {
                    Button("Select it in the results") {
                        model.selection = check.triple
                        dismiss()
                    }
                }
                Button("See its curve") {
                    openWindow(id: SolutionCurveView.windowID, value: check.triple)
                    dismiss()
                }
            }
        }
    }

    private func field(_ title: String, prompt: String, text: Binding<String>) -> some View {
        TextField(title, text: text, prompt: Text(prompt))
            .textFieldStyle(.roundedBorder)
            .accessibilityLabel(title)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(Palette.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

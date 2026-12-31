import SwiftUI

@MainActor
final class ChallengeDraft: ObservableObject, Identifiable {
    struct Option: Identifiable {
        let id = UUID()
        var text = ""
    }

    let id: UUID
    let isNew: Bool

    @Published var title = "" { didSet { changed() } }
    @Published var author = "" { didSet { changed() } }
    @Published var introduction = "" { didSet { changed() } }
    @Published var primes = "2, 3, 5" { didSet { searchChanged() } }
    @Published var cutoff = "128" { didSet { searchChanged() } }
    @Published var asksQuestion = false { didSet { changed() } }
    @Published var prompt = "" { didSet { changed() } }
    @Published var options = [Option(), Option(), Option()] { didSet { changed() } }
    @Published var correct: UUID? { didSet { changed() } }
    @Published var explanation = "" { didSet { changed() } }

    @Published private(set) var answers: SearchResult?
    @Published private(set) var issue: String?
    @Published private(set) var working = false

    private var work: Task<Void, Never>?

    init() {
        id = UUID()
        isNew = true
    }

    init(_ definition: SharedChallenge) {
        id = definition.id
        isNew = false
        title = definition.title
        author = definition.author
        introduction = definition.introduction
        primes = definition.primes.map(String.init).joined(separator: ", ")
        cutoff = String(definition.cutoff)
        if let question = definition.question {
            asksQuestion = true
            prompt = question.prompt
            options = question.options.map { Option(text: $0) }
            correct = options[question.correct].id
            explanation = question.explanation
        }
    }

    func definition() throws -> SharedChallenge {
        let parameters = try SearchParameters(primeInput: primes, cutoffInput: cutoff)
        var question: SharedChallenge.OwnQuestion?
        if asksQuestion {
            // Unused answer boxes are left out.
            let used = options.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            guard let index = used.firstIndex(where: { $0.id == correct }) else { throw SharedChallenge.Problem.options }
            question = .init(prompt: prompt, options: used.map(\.text), correct: index, explanation: explanation)
        }
        return try SharedChallenge(id: id, title: title, author: author, introduction: introduction,
                                   primes: parameters.primes, cutoff: parameters.cutoff, question: question).validated()
    }

    /// Computes the answers, then hands over the finished challenge.
    func finish(_ completion: @escaping (PreparedChallenge) -> Void) {
        compute { [self] in try definition() } completion: { completion($0) }
    }

    /// Computes the answers without needing the text to be filled in yet.
    func showAnswers() {
        compute { [self] in
            let parameters = try SearchParameters(primeInput: primes, cutoffInput: cutoff)
            return SharedChallenge(title: "Preview", author: "", introduction: "Preview",
                                   primes: parameters.primes, cutoff: parameters.cutoff, question: nil)
        } completion: { _ in }
    }

    func cancel() {
        work?.cancel()
        work = nil
        working = false
    }

    private func compute(_ source: () throws -> SharedChallenge, completion: @escaping (PreparedChallenge) -> Void) {
        cancel()
        issue = nil
        do {
            let definition = try source()
            working = true
            work = Task {
                do {
                    let prepared = try await PreparedChallenge.prepare(definition)
                    guard !Task.isCancelled else { return }
                    working = false
                    answers = prepared.result
                    completion(prepared.challenge)
                } catch {
                    guard !Task.isCancelled else { return }
                    working = false
                    issue = error.localizedDescription
                }
            }
        } catch {
            issue = error.localizedDescription
        }
    }

    private func changed() {
        cancel()
        issue = nil
    }

    private func searchChanged() {
        changed()
        answers = nil
    }
}

struct ChallengeEditor: View {
    @ObservedObject var draft: ChallengeDraft
    let save: (PreparedChallenge) -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(draft.isNew ? "New challenge" : "Edit challenge")
                        .font(.system(size: 21, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)

                    field("Title", text: $draft.title, prompt: "The missing sum")
                    field("Your name (optional)", text: $draft.author, prompt: "Shown to students")
                    field("Introduction", text: $draft.introduction,
                          prompt: "Tell students what they may use and what to look for.", lines: 3...6)
                    search
                    question
                }
                .padding(22)
            }

            Divider()
            footer
        }
        .frame(width: 590, height: 640)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
        .onDisappear { draft.cancel() }
    }

    private var search: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 14) {
                field("Allowed primes", text: $draft.primes, prompt: "2, 3, 5")
                field("Largest total", text: $draft.cutoff, prompt: "128").frame(width: 150)
            }
            Text("Every challenge asks how many sums there are and whether the search can stop. The app works out both answers.")
                .font(.system(size: 13))
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            if let answers = draft.answers {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sums: \(answers.solutions.count.formatted())")
                    Text("Can you stop? \(StoppingVerdict(answers.coverage).text)")
                    Text(answers.stoppingReason)
                        .foregroundStyle(Palette.muted)
                }
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            } else {
                Button("Show the answers") { draft.showAnswers() }
                    .disabled(draft.working)
            }
        }
        .padding(15)
        .modifier(Panel())
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 11) {
            Toggle("Add a question of your own", isOn: $draft.asksQuestion)
                .font(.system(size: 13, weight: .semibold))
            if draft.asksQuestion {
                field("Question", text: $draft.prompt, prompt: "Why must one of the numbers be 1?")
                VStack(alignment: .leading, spacing: 7) {
                    label("Answers. Select the correct one.")
                    ForEach($draft.options) { $option in
                        let number = (draft.options.firstIndex { $0.id == option.id } ?? 0) + 1
                        HStack(spacing: 8) {
                            Button { draft.correct = option.id } label: {
                                Image(systemName: draft.correct == option.id ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 16))
                                    .foregroundStyle(draft.correct == option.id ? Palette.success : Palette.muted)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Answer \(number) is correct")
                            .accessibilityAddTraits(draft.correct == option.id ? .isSelected : [])
                            TextField("Answer \(number)", text: $option.text)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                    if draft.options.count < SharedChallenge.maximumOptions {
                        Button("Add another answer") { draft.options.append(.init()) }
                            .controlSize(.small)
                    }
                }
                field("Explanation, shown after answering", text: $draft.explanation,
                      prompt: "Say why the correct answer is right.", lines: 2...5)
                Text("The app can’t check this question, so read your answer over before sharing.")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.muted)
            }
        }
        .padding(15)
        .modifier(Panel())
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if let issue = draft.issue {
                Label(issue, systemImage: "exclamationmark.circle")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if draft.working { ProgressView().controlSize(.small) }
            Button("Cancel", role: .cancel) { close() }
                .keyboardShortcut(.cancelAction)
            Button("Save challenge") { draft.finish(save) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(draft.working)
        }
        .padding(15)
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 12, weight: .semibold))
    }

    private func field(_ title: String, text: Binding<String>, prompt: String, lines: ClosedRange<Int> = 1...1) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            label(title).accessibilityHidden(true)
            TextField(title, text: text, prompt: Text(prompt), axis: lines.upperBound > 1 ? .vertical : .horizontal)
                .lineLimit(lines)
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
        }
    }
}

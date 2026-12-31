import SwiftUI

/// Remembers the best score for each finished challenge on this Mac.
@MainActor
final class ChallengeProgress: ObservableObject {
    @Published private(set) var best: [String: Int]
    private var attempts: [String: Int]

    private static let key = "challenge-best-scores"
    private static let attemptsKey = "challenge-attempts"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        best = defaults.dictionary(forKey: Self.key) as? [String: Int] ?? [:]
        attempts = defaults.dictionary(forKey: Self.attemptsKey) as? [String: Int] ?? [:]
    }

    /// Counts an attempt once the first answer is revealed, and returns its number.
    func startAttempt(_ challenge: Challenge) -> Int {
        let number = (attempts[challenge.id] ?? 0) + 1
        attempts[challenge.id] = number
        defaults.set(attempts, forKey: Self.attemptsKey)
        return number
    }

    /// Used when a challenge is removed or its questions change.
    func forget(_ challenge: Challenge) {
        best[challenge.id] = nil
        attempts[challenge.id] = nil
        defaults.set(best, forKey: Self.key)
        defaults.set(attempts, forKey: Self.attemptsKey)
    }

    func record(_ score: Int, for challenge: Challenge) {
        guard score > best[challenge.id] ?? -1 else { return }
        best[challenge.id] = score
        defaults.set(best, forKey: Self.key)
    }

    var finishedCount: Int { Challenge.all.count { best[$0.id] != nil } }
}

@MainActor
final class ChallengeModel: ObservableObject {
    @Published private(set) var challenge = Challenge.all[0]
    /// One chosen option for each question answered so far. Answers are final until the challenge restarts.
    @Published private(set) var answers: [Int] = []
    @Published private(set) var outcome: ChallengeOutcome?
    @Published private(set) var running = false
    @Published private(set) var issue: String?
    @Published var choice: Int?
    /// The student’s own words, for the answers they hand in.
    @Published var ownWords = ""
    private(set) var attempt = 0

    let progress: ChallengeProgress
    private var work: Task<Void, Never>?

    init(progress: ChallengeProgress? = nil) {
        self.progress = progress ?? ChallengeProgress()
    }

    var isFinished: Bool { answers.count == challenge.questions.count }

    var score: Int {
        answers.indices.count { isCorrect(question: $0) }
    }

    var next: Challenge? {
        Challenge.all.firstIndex { $0.id == challenge.id }
            .flatMap { $0 + 1 < Challenge.all.count ? Challenge.all[$0 + 1] : nil }
    }

    func correctOption(question: Int) -> Int? {
        outcome.flatMap { challenge.questions[question].correctOption(for: $0) }
    }

    func isCorrect(question: Int) -> Bool {
        answers.indices.contains(question) && answers[question] == correctOption(question: question)
    }

    func open(_ challenge: Challenge) {
        work?.cancel()
        self.challenge = challenge
        answers = []
        outcome = nil
        running = false
        issue = nil
        choice = nil
        ownWords = ""
        attempt = 0
    }

    func restart() { open(challenge) }

    func submit() {
        guard let choice, !isFinished, !running else { return }
        guard outcome == nil else { return accept(choice) }

        running = true
        issue = nil
        let challenge = challenge
        work = Task {
            let result = await Task.detached(priority: .userInitiated) { Result { try challenge.run() } }.value
            guard !Task.isCancelled else { return }
            running = false
            switch result {
            case .success(let outcome):
                self.outcome = outcome
                attempt = progress.startAttempt(challenge)
                accept(choice)
            case .failure(let error):
                issue = error.localizedDescription
            }
        }
    }

    private func accept(_ option: Int) {
        answers.append(option)
        choice = nil
        if isFinished { progress.record(score, for: challenge) }
    }

    /// Nil until the challenge is finished.
    func answerReport(name: String) -> String? {
        guard isFinished else { return nil }
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let words = ownWords.trimmingCharacters(in: .whitespacesAndNewlines)
        var lines = [
            "MathProofBound — Challenge answers",
            "",
            "Challenge: \(challenge.title)" + (challenge.author.map { " (by \($0))" } ?? ""),
            "Name: \(name.isEmpty ? "not given" : name)",
            "Score: \(score) of \(challenge.questions.count)",
            "Attempt: \(attempt) on this Mac",
        ]
        if case .search(let primes, let cutoff) = challenge.task {
            lines.append("Search: primes \(primes.map(String.init).joined(separator: ", ")), totals up to \(cutoff.formatted())")
        }
        for (index, question) in challenge.questions.enumerated() {
            lines += ["", "\(index + 1). \(question.prompt)", "   Answer: \(question.options[answers[index]])"]
            if isCorrect(question: index) {
                lines.append("   Correct")
            } else if let correct = correctOption(question: index) {
                lines.append("   Not correct. The answer is: \(question.options[correct])")
            }
        }
        lines += ["", "In my own words:", words.isEmpty ? "(left blank)" : words]
        return lines.joined(separator: "\n") + "\n"
    }
}

/// Opens challenge files and saves new or edited challenges.
@MainActor
final class ChallengeDesk: ObservableObject {
    @Published private(set) var opening = false
    @Published var issue: String?
    /// An opened file that would replace a different version already on this Mac.
    @Published var replacement: PreparedChallenge?
    @Published var draft: ChallengeDraft?

    let model: ChallengeModel
    let library: ChallengeLibrary
    private var work: Task<Void, Never>?

    init(model: ChallengeModel, library: ChallengeLibrary) {
        self.model = model
        self.library = library
    }

    func open(_ url: URL) {
        work?.cancel()
        opening = true
        work = Task {
            do {
                let prepared = try await PreparedChallenge.prepare(SharedChallenge(contentsOf: url)).challenge
                guard !Task.isCancelled else { return }
                opening = false
                if let existing = library.items.first(where: { $0.id == prepared.id }), existing != prepared {
                    replacement = prepared
                } else {
                    save(prepared)
                }
            } catch {
                guard !Task.isCancelled else { return }
                opening = false
                issue = error.localizedDescription
            }
        }
    }

    func save(_ item: PreparedChallenge) {
        let unchanged = library.items.contains(item)
        library.save(item)
        if !unchanged { model.progress.forget(item.challenge) }
        // Opening the same file again keeps answers already in progress.
        if !unchanged || model.challenge.id != item.challenge.id { model.open(item.challenge) }
    }

    func remove(_ item: PreparedChallenge) {
        library.remove(item)
        model.progress.forget(item.challenge)
        if model.challenge.id == item.challenge.id { model.open(Challenge.all[0]) }
    }
}

struct ChallengesView: View {
    static let windowID = "math-proof-bound-challenges"

    @StateObject private var desk = ChallengeDesk(model: ChallengeModel(), library: ChallengeLibrary())

    var body: some View {
        ChallengesContent(desk: desk)
            .onOpenURL { desk.open($0) }
    }
}

struct ChallengesContent: View {
    @ObservedObject var desk: ChallengeDesk
    @ObservedObject var model: ChallengeModel
    @ObservedObject var progress: ChallengeProgress
    @ObservedObject var library: ChallengeLibrary
    @Environment(\.openWindow) private var openWindow
    @StateObject private var export = ReportExportState()
    @AppStorage("student-name") private var studentName = ""
    @State private var importing = false
    @State private var handingIn = false
    @State private var removing: PreparedChallenge?

    init(desk: ChallengeDesk) {
        self.desk = desk
        model = desk.model
        progress = desk.model.progress
        library = desk.library
    }

    private static let endID = "end"

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                list
                Divider()
                listActions
            }
            .frame(width: 262)
            .background(Palette.panel)
            Divider()
            detail
        }
        .frame(minWidth: 800, minHeight: 540)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
        .modifier(ReportExporter(state: export, filename: "Challenge answers"))
        .sheet(item: $desk.draft) { draft in
            ChallengeEditor(draft: draft) { item in
                desk.save(item)
                desk.draft = nil
            } close: {
                desk.draft = nil
            }
        }
        .onChange(of: model.answers.isEmpty) { _, empty in if empty { handingIn = false } }
    }

    // MARK: List

    private var listActions: some View {
        HStack(spacing: 8) {
            Button("New") { desk.draft = ChallengeDraft() }
                .help("Write a challenge to share")
            Button("Open file…") { importing = true }
                .disabled(desk.opening)
            if desk.opening { ProgressView().controlSize(.small) }
            Spacer(minLength: 0)
        }
        .padding(12)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.challenge]) { outcome in
            switch outcome {
            case .success(let url): desk.open(url)
            case .failure(let error): desk.issue = error.localizedDescription
            }
        }
        .alert("Couldn’t open the challenge", isPresented: Binding(
            get: { desk.issue != nil }, set: { if !$0 { desk.issue = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(desk.issue ?? "")
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text("Challenges")
                    .font(.system(size: 21, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("\(progress.finishedCount) of \(Challenge.all.count) finished")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.muted)

                ForEach(Challenge.Level.allCases, id: \.self) { level in
                    Text(level.rawValue)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.muted)
                        .padding(.top, 15)
                        .padding(.bottom, 2)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(challenges(at: level)) { row($0) }
                    if level == .added, library.items.isEmpty {
                        Text("Write one for your class, or open a file someone sent you.")
                            .font(.system(size: 12))
                            .foregroundStyle(Palette.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .confirmationDialog("Replace “\(library.items.first { $0.id == desk.replacement?.id }?.definition.title ?? "")”?", isPresented: Binding(
            get: { desk.replacement != nil }, set: { if !$0 { desk.replacement = nil } }
        ), presenting: desk.replacement) { item in
            Button("Replace") { desk.save(item) }
        } message: { _ in
            Text("This file has a different version of a challenge you already have. Replacing it clears your score.")
        }
    }

    private func challenges(at level: Challenge.Level) -> [Challenge] {
        level == .added ? library.items.map(\.challenge) : Challenge.all.filter { $0.level == level }
    }

    private func row(_ challenge: Challenge) -> some View {
        let selected = challenge.id == model.challenge.id
        let best = progress.best[challenge.id]
        return Button { model.open(challenge) } label: {
            HStack(spacing: 8) {
                Image(systemName: best == nil ? "circle" : "checkmark.circle.fill")
                    .foregroundStyle(best == nil ? Palette.muted : Palette.success)
                    .accessibilityHidden(true)
                Text(challenge.title)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Palette.accent : Palette.ink)
                Spacer(minLength: 4)
                if let best {
                    Text("\(best)/\(challenge.questions.count)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Palette.muted)
                }
            }
            .padding(.horizontal, 9)
            .frame(minHeight: 30)
            .background(selected ? Palette.selection : .clear, in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(challenge.title)
        .accessibilityValue(best.map { "Finished, best score \($0) of \(challenge.questions.count)" } ?? "Not finished")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Detail

    private var detail: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(model.challenge.title)
                                .font(.system(size: 27, weight: .semibold))
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            Spacer(minLength: 0)
                            if let item = library.item(for: model.challenge) { manage(item) }
                        }
                        if let author = model.challenge.author {
                            Text("By \(author)")
                                .font(.system(size: 13))
                                .foregroundStyle(Palette.muted)
                        }
                        paragraph(model.challenge.introduction)
                    }

                    ForEach(0...min(model.answers.count, model.challenge.questions.count - 1), id: \.self) { index in
                        questionPanel(index)
                        if index == 0, let outcome = model.outcome { outcomePanel(outcome) }
                    }

                    if model.isFinished {
                        finish
                        if handingIn { handIn }
                    }
                    Color.clear.frame(height: 1).id(Self.endID)
                }
                .padding(22)
                .frame(maxWidth: 760, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .id(model.challenge.id)
            .onChange(of: model.answers.count) { _, count in
                if count > 0 { withAnimation { reader.scrollTo(Self.endID, anchor: .bottom) } }
            }
            .onChange(of: handingIn) { _, shown in
                if shown { withAnimation { reader.scrollTo(Self.endID, anchor: .bottom) } }
            }
        }
    }

    private func manage(_ item: PreparedChallenge) -> some View {
        HStack(spacing: 8) {
            Button("Share…") {
                do {
                    export.present(EvidenceDocument(text: try item.definition.fileText()), as: .challenge,
                                   named: item.definition.filename)
                } catch {
                    export.error = error.localizedDescription
                }
            }
            .help("Save a file to send to students")
            Menu {
                Button("Edit") { desk.draft = ChallengeDraft(item.definition) }
                Button("Remove…", role: .destructive) { removing = item }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderedButton)
            .menuIndicator(.hidden)
            .accessibilityLabel("More actions")
        }
        .fixedSize()
        .confirmationDialog("Remove “\(item.definition.title)”?", isPresented: Binding(
            get: { removing != nil }, set: { if !$0 { removing = nil } }
        ), presenting: removing) { item in
            Button("Remove", role: .destructive) { desk.remove(item) }
        } message: { _ in
            Text("It will be gone from this Mac, along with your score. Files you saved are not affected.")
        }
    }

    private func questionPanel(_ index: Int) -> some View {
        let question = model.challenge.questions[index]
        let answered = index < model.answers.count
        return VStack(alignment: .leading, spacing: 10) {
            Text(index == 0 ? "Predict" : "Question \(index + 1)")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.muted)
            Text(question.prompt)
                .font(.system(size: 17, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(question.options.indices, id: \.self) { option in
                    optionRow(question.options[option], option: option, question: index, answered: answered)
                }
            }

            if answered {
                feedback(question, correct: model.isCorrect(question: index))
            } else {
                if let issue = model.issue {
                    Label(issue, systemImage: "exclamationmark.circle")
                        .foregroundStyle(Palette.warning)
                }
                HStack(spacing: 10) {
                    Button(index == 0 ? runLabel : "Check answer") { model.submit() }
                        .buttonStyle(PrimaryButtonStyle())
                        .keyboardShortcut(.defaultAction)
                        .disabled(model.choice == nil || model.running)
                    if model.running { ProgressView().controlSize(.small) }
                }
            }
        }
        .padding(16)
        .modifier(Panel())
    }

    private var runLabel: String {
        if case .match = model.challenge.task { return "Compare the lists" }
        return "Run the search"
    }

    private func optionRow(_ text: String, option: Int, question: Int, answered: Bool) -> some View {
        let chosen = answered ? model.answers[question] == option : model.choice == option
        let correct = answered && model.correctOption(question: question) == option
        let wrong = answered && chosen && !correct
        let icon = correct ? "checkmark.circle.fill" : wrong ? "xmark.circle" : chosen ? "largecircle.fill.circle" : "circle"
        let color = correct ? Palette.success : wrong ? Palette.warning : chosen ? Palette.accent : Palette.muted
        let note = correct ? (chosen ? "Your answer, correct" : "Correct answer") : wrong ? "Your answer, not correct" : ""

        return Button { model.choice = option } label: {
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                Image(systemName: icon).foregroundStyle(color)
                    .accessibilityHidden(true)
                Text(text)
                    .foregroundStyle(answered && !chosen && !correct ? Palette.muted : Palette.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if answered && chosen {
                    Text("Your answer")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Palette.muted)
                }
            }
            .font(.system(size: 14))
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(correct ? Palette.successSurface : !answered && chosen ? Palette.selection : Palette.canvas,
                        in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!answered && !model.running)
        .accessibilityLabel(text)
        .accessibilityValue(note)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func feedback(_ question: ChallengeQuestion, correct: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(correct ? "Correct" : "Not this time")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(correct ? Palette.success : Palette.warning)
            paragraph(model.outcome.map(question.explanation(for:)) ?? "")
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Results

    @ViewBuilder
    private func outcomePanel(_ outcome: ChallengeOutcome) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            switch outcome {
            case .search(let result):
                // Says only what was searched. Whether that is everything is the next question.
                resultTitle("Found \(result.solutions.count == 1 ? "1 sum" : "\(result.solutions.count.formatted()) sums") up to \(result.parameters.cutoff.formatted())")
                let shown = result.scored.suffix(12)
                if !shown.isEmpty {
                    if shown.count < result.scored.count {
                        paragraph("The \(shown.count) with the largest totals:")
                    }
                    grid(shown.map(\.equation))
                }
            case .match(let comparison):
                resultTitle(comparison.headline)
                paragraph("The first 12 primes, with the curve’s number and then the wave’s:")
                grid(comparison.rows.prefix(12).map {
                    "\($0.matches ? "✓" : "✗") \($0.prime):  \($0.curveValue), \($0.waveValue)"
                })
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.line) }
    }

    private func resultTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .accessibilityAddTraits(.isHeader)
    }

    private func grid(_ items: [String]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), alignment: .leading)], alignment: .leading, spacing: 5) {
            ForEach(items, id: \.self) { item in
                Text(item).font(.system(size: 13, design: .monospaced))
            }
        }
        .textSelection(.enabled)
    }

    private var finish: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("You got \(model.score) of \(model.challenge.questions.count)")
                .font(.system(size: 19, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) {
                if let next = model.next {
                    Button("Next: \(next.title)") { model.open(next) }
                        .buttonStyle(PrimaryButtonStyle())
                        .keyboardShortcut(handingIn ? nil : .defaultAction)
                }
                // Comes before “Try again”, which would otherwise sit where “Check answer” just was.
                if !handingIn {
                    Button("Hand in answers") { handingIn = true }
                }
                Button("Try again") { model.restart() }
                if case .match = model.challenge.task {
                    Button("Open Curve and Wave Match") { openWindow(id: CurveWaveMatchView.windowID) }
                }
            }
        }
        .padding(16)
        .modifier(Panel())
    }

    private var handIn: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Hand in your answers")
                .font(.system(size: 17, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            TextField("Your name", text: $studentName, prompt: Text("Your name"))
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 280)
            TextField("In your own words", text: $model.ownWords,
                      prompt: Text("In your own words: can you stop searching, and why?"), axis: .vertical)
                .lineLimit(3...8)
                .textFieldStyle(.roundedBorder)
            Button("Save answers…") {
                if let report = model.answerReport(name: studentName) {
                    export.present(EvidenceDocument(text: report), named: "Answers - \(model.challenge.filename)")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(16)
        .modifier(Panel())
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundStyle(Palette.muted)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}

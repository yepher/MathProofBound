import SwiftUI
import UniformTypeIdentifiers

/// Red pen on white paper. Red marks actions, selections, and data.
/// Warnings are amber and conditional results slate, so red never signals an error.
enum Palette {
    static let accent = adaptive(0xB3122A, 0xFF9CA0)
    static let action = adaptive(0xB3122A, 0xD6303F)
    static let onAction = adaptive(0xFFFFFF, 0xFFFFFF)
    static let canvas = adaptive(0xF4F4F5, 0x161617)
    static let panel = adaptive(0xFFFFFF, 0x212123)
    static let line = adaptive(0xDCDCDF, 0x3D3D41)
    static let equation = adaptive(0xFBE9EB, 0x43191E)
    static let onEquation = adaptive(0xB3122A, 0xFF9CA0)
    static let selection = adaptive(0xFBE9EB, 0x43191E)
    static let mark = adaptive(0xD11F3A, 0xFF6B73)
    static let ink = adaptive(0x1B1B1D, 0xF3F3F5)
    static let muted = adaptive(0x56565B, 0xB9B9BF)
    static let success = adaptive(0x1B6638, 0x92D9A6)
    static let successSurface = adaptive(0xE5F2E7, 0x22382A)
    static let warning = adaptive(0x8A5300, 0xF0C078)
    static let conditional = adaptive(0x3F4A5A, 0xC5CEDB)
    static let conditionalSurface = adaptive(0xE9ECF1, 0x2C333D)

    private static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
                           green: CGFloat((hex >> 8) & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
}

struct WorkspaceView: View {
    @ObservedObject var model: SearchModel
    @ObservedObject var saved: SavedWorkStore
    @Environment(\.openWindow) private var openWindow
    @FocusState private var focus: Field?
    @StateObject private var reportExport = ReportExportState()
    @StateObject private var presentation = WorkspacePresentation()

    private enum Field: Hashable {
        case primes
        case cutoff
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            searchForm
            if let result = model.result {
                results(for: result)
            } else if model.inProgress {
                ProgressView("Searching for solutions…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView("Your solutions will appear here", systemImage: "list.number",
                                       description: Text("Choose the allowed primes and run a search."))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
        .modifier(ReportExporter(state: reportExport, filename: "MathProofBound search report"))
        .sheet(item: $presentation.comparison) { launch in
            CompareCutoffsView(launch: launch, saved: saved)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Text("Integer triple search")
                .font(.system(size: 21, weight: .semibold))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 10)

            Button {
                openWindow(id: ChallengesView.windowID)
            } label: {
                Label("Challenges", systemImage: "flag.checkered")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .fixedSize()

            Menu {
                Button("Walk me through it") { openWindow(id: FirstSearchWalkthrough.windowID) }
                Button("Curve of a Solution") {
                    openWindow(id: SolutionCurveView.windowID, value: model.selection ?? SolutionCurveView.example)
                }
                Button("Math Bridge") { openWindow(id: MathBridgeView.windowID) }
                Button("Curve and Wave Match") { openWindow(id: CurveWaveMatchView.windowID) }
            } label: {
                Label("Explore", systemImage: "safari")
            }
            .menuStyle(.borderedButton)
            .fixedSize()
            .controlSize(.large)

            savedMenu

            Menu {
                ForEach(SearchPreset.examples) { preset in
                    Button {
                        model.choose(preset)
                    } label: {
                        Label(preset.name + " · " + preset.primes,
                              systemImage: preset.id == model.activePreset ? "checkmark" : preset.icon)
                    }
                }
            } label: {
                Label("Examples", systemImage: "square.grid.2x2")
            }
            .menuStyle(.borderedButton)
            .fixedSize()
            .controlSize(.large)
            .disabled(model.inProgress)
        }
    }

    private var savedMenu: some View {
        Menu {
            if let result = model.result {
                let item = SavedWork(search: result.parameters)
                Button {
                    saved.save(item)
                } label: {
                    Label(saved.contains(item) ? "Search saved" : "Save completed search", systemImage: "bookmark")
                }
                .disabled(saved.contains(item))
            }
            if saved.items.isEmpty {
                Text("No saved searches or comparisons")
            } else {
                Divider()
                ForEach(saved.items) { work in
                    Button {
                        reopen(work)
                    } label: {
                        Label(work.title, systemImage: work.isComparison ? "rectangle.split.2x1" : "magnifyingglass")
                    }
                }

                Divider()
                Menu("Remove saved item") {
                    ForEach(saved.items) { work in
                        Button(work.title, role: .destructive) { saved.remove(work) }
                    }
                }
            }
        } label: {
            Label("Saved", systemImage: "bookmark")
        }
        .menuStyle(.borderedButton)
        .fixedSize()
        .controlSize(.large)
        .disabled(model.inProgress)
    }

    private func reopen(_ work: SavedWork) {
        guard let parameters = work.validatedParameters(), let first = parameters.first else { return }
        if parameters.count == 2, let last = parameters.last {
            presentation.comparison = ComparisonLaunch(reference: first, other: last)
        } else {
            model.reopen(first)
        }
    }

    private var searchForm: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center, spacing: 17) {
                Text("a + b = c")
                    .font(.system(size: 27, weight: .medium, design: .serif))
                    .foregroundStyle(Palette.onEquation)
                    .padding(.horizontal, 14)
                    .frame(height: 54)
                    .background(Palette.equation, in: RoundedRectangle(cornerRadius: 9))
                    .accessibilityLabel("a plus b equals c")

                inputField("Allowed primes", prompt: "2, 3, 5", value: $model.primeInput, field: .primes)
                    .frame(maxWidth: .infinity)

                inputField("Maximum c", prompt: "128", value: $model.cutoffInput, field: .cutoff)
                    .frame(width: 126)

                VStack(alignment: .trailing, spacing: 5) {
                    Spacer().frame(height: 14)
                    searchButton
                }
            }

            HStack {
                if let issue = model.issue {
                    Label(issue, systemImage: "exclamationmark.circle")
                        .foregroundStyle(Palette.warning)
                        .accessibilityAddTraits(.updatesFrequently)
                } else {
                    Text("Finds positive sums where only these primes divide a, b, and c, and a and b share no prime factor.")
                        .foregroundStyle(Palette.muted)
                }
                Spacer(minLength: 8)
                Button("Check my sum") { presentation.checkingSum = true }
                    .controlSize(.small)
                    .help("See whether a sum belongs in this search, and why")
                    .popover(isPresented: $presentation.checkingSum, arrowEdge: .bottom) {
                        SumCheckView(model: model)
                    }
            }
        }
        .font(.system(size: 12))
        .padding(12)
        .modifier(Panel())
    }

    private var searchButton: some View {
        Group {
            if model.inProgress {
                Button("Cancel", role: .cancel) { model.cancel() }
                    .buttonStyle(.bordered)
            } else {
                Button { model.run() } label: {
                    Label("Run search", systemImage: "magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 5)
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .fixedSize()
        .controlSize(.large)
    }

    private func inputField(_ title: String, prompt: String, value: Binding<String>, field: Field) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .accessibilityHidden(true)
            TextField(title, text: value, prompt: Text(prompt))
                .font(.system(size: 15, design: .monospaced))
                .textFieldStyle(.plain)
                .focused($focus, equals: field)
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(Palette.canvas, in: RoundedRectangle(cornerRadius: 7))
                .overlay {
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(focus == field ? Palette.accent : Palette.line,
                                      lineWidth: focus == field ? 1.5 : 1)
                }
                .onSubmit { model.run() }
                .disabled(model.inProgress)
        }
    }

    private func results(for result: SearchResult) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text(result.headline)
                    .font(.system(size: 23, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)

                Text(result.coverageExplanation)
                    .font(.system(size: 13))
                    .foregroundStyle(result.coverage.verifiesAll ? Palette.success : Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(alignment: .center) {
                    Text("Allowed primes: \(result.parameters.primes.map(String.init).joined(separator: ", "))")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.muted)
                    Spacer(minLength: 6)
                    Button {
                        presentation.comparison = ComparisonLaunch(result: result)
                    } label: {
                        Label("Compare cutoffs", systemImage: "rectangle.split.2x1")
                    }
                    .controlSize(.small)
                    .disabled(model.inProgress)

                    Menu {
                        Button("Evidence report") { reportExport.present(EvidenceDocument(result: result)) }
                        Button("Lean proof") {
                            do {
                                let proof = try LeanExport(result)
                                reportExport.present(EvidenceDocument(text: proof.text), as: .leanSource,
                                                     named: "MathProofBound proof")
                            } catch {
                                reportExport.error = error.localizedDescription
                            }
                        }
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .menuStyle(.borderedButton)
                    .fixedSize()
                    .controlSize(.small)
                }

                if model.inProgress {
                    updateNotice("Searching… Showing the last completed results.")
                } else if model.hasUnrunChanges {
                    updateNotice("Inputs changed. Run the search to update these results.")
                }

                if let summary = result.qualitySummary {
                    HStack(spacing: 10) {
                        Text(summary)
                            .font(.system(size: 12))
                            .foregroundStyle(Palette.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 6)
                        Picker("Show solutions as", selection: $presentation.display) {
                            ForEach(SolutionDisplay.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .controlSize(.small)
                        .fixedSize()
                    }
                }

                if presentation.display == .chart, !result.solutions.isEmpty {
                    QualityChart(solutions: result.scored, selection: $model.selection)
                } else {
                    solutionsTable(result)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .modifier(Panel())

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    coverage(result)
                    if let solution = result.scored.first(where: { $0.id == model.selection }) {
                        solutionDetails(solution, primes: result.parameters.primes)
                    }
                }
                .padding(.trailing, 1)
            }
            .scrollIndicators(.automatic)
            .frame(width: 320)
        }
    }

    private func updateNotice(_ message: String) -> some View {
        Label(message, systemImage: "clock")
            .font(.system(size: 12))
            .foregroundStyle(Palette.warning)
    }

    @ViewBuilder
    private func solutionsTable(_ result: SearchResult) -> some View {
        if result.solutions.isEmpty {
            if case .complete = result.coverage {
                ContentUnavailableView("No solutions", systemImage: "checkmark.circle",
                                       description: Text("The stopping rule rules out every triple for these primes."))
            } else {
                ContentUnavailableView("No solutions in this range", systemImage: "magnifyingglass",
                                       description: Text("Try a different prime set or increase the cutoff."))
            }
        } else {
            Table(result.scored.sorted(using: presentation.sortOrder), selection: $model.selection,
                  sortOrder: $presentation.sortOrder) {
                TableColumn("a", value: \.a) { row in number(row.a) }
                TableColumn("b", value: \.b) { row in number(row.b) }
                TableColumn("c (total)", value: \.c) { row in number(row.c, emphasized: true) }
                TableColumn("Quality", value: \.quality) { row in
                    Text(row.qualityText)
                        .font(.system(size: 13, weight: row.isHit ? .semibold : .regular, design: .monospaced))
                        .foregroundStyle(row.isHit ? Palette.ink : Palette.muted)
                        .padding(.vertical, 2)
                }
            }
            .tableStyle(.inset(alternatesRowBackgrounds: false))
            .scrollContentBackground(.hidden)
            .background(Palette.canvas, in: RoundedRectangle(cornerRadius: 8))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line) }
            .accessibilityLabel("Solutions with quality scores")
        }
    }

    private func number(_ value: Int, emphasized: Bool = false) -> some View {
        Text(value.formatted())
            .font(.system(size: 13, weight: emphasized ? .semibold : .regular, design: .monospaced))
            .padding(.vertical, 2)
    }

    private func coverage(_ result: SearchResult) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Search coverage")
                .font(.system(size: 18, weight: .semibold))
                .accessibilityAddTraits(.isHeader)

            coverageBadge(result)

            detailRow("Searched through c", result.parameters.cutoff.formatted())
            detailRow("Allowed integers checked", result.candidateCount.formatted())
            if let bound = result.coverage.stoppingBound {
                detailRow(bound.isConjectural ? "Conditional cutoff" : "Stopping cutoff", bound.cutoff.formatted())
            }
            Divider()

            coverageDetails(result)
        }
        .padding(14)
        .modifier(Panel())
        .accessibilityElement(children: .contain)
    }

    private func coverageBadge(_ result: SearchResult) -> some View {
        let title: String
        var conditional = false
        switch result.coverage {
        case .complete:
            title = "All solutions verified"
        case .conditional:
            title = "Complete if c < rad(abc)² holds"
            conditional = true
        default:
            title = "Complete through c = \(result.parameters.cutoff.formatted())"
        }

        return Label(title, systemImage: conditional ? "questionmark.circle" : "checkmark.circle.fill")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(conditional ? Palette.conditional : Palette.success)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 9)
            .padding(.horizontal, 9)
            .background(conditional ? Palette.conditionalSurface : Palette.successSurface, in: RoundedRectangle(cornerRadius: 7))
    }

    @ViewBuilder
    private func coverageDetails(_ result: SearchResult) -> some View {
        let coverage = result.coverage
        VStack(alignment: .leading, spacing: 7) {
            switch coverage {
            case .complete(let bound):
                Text("Every solution lies within the stopping cutoff. The search matches the independently established count of \(bound.solutionCount ?? result.solutions.count).")
            case .conditional:
                Text("Every total through the cutoff was checked. Calling the list complete also relies on a bound that has not been proved.")
            case .belowStoppingCutoff(let bound) where bound.isConjectural:
                if bound.isWithinSearchLimit {
                    Text("The app has no proven stopping rule for these primes. Searching through c = \(bound.cutoff.formatted()) gives a list that is complete if c < rad(abc)² always holds.")
                    Button("Search to conditional cutoff") { model.runToStoppingCutoff() }
                        .disabled(model.hasUnrunChanges || model.inProgress)
                } else {
                    Text("The app has no proven stopping rule for these primes, and the conditional cutoff is above its search limit of \(SearchParameters.maximumCutoff.formatted()).")
                }
            case .belowStoppingCutoff(let bound):
                Text("Search through c = \(bound.cutoff.formatted()) to verify the full list for these primes.")
                Button("Search to stopping cutoff") { model.runToStoppingCutoff() }
                    .disabled(model.hasUnrunChanges || model.inProgress)
            case .bounded:
                Text("A stopping rule is needed to verify the full list for these primes.")
            case .boundMismatch:
                Label("Global verification withheld", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Palette.warning)
                Text(result.coverageExplanation)
            }

            switch coverage.stoppingBound?.source {
            case .twoPrimes, .elementary:
                argument("Why this cutoff holds", coverage)
            case .conjectural:
                argument("What this cutoff assumes", coverage)
                if let url = URL(string: StoppingBound.conjectureURL) {
                    Link("About the abc conjecture", destination: url)
                        .font(.system(size: 12, weight: .medium))
                }
            case .published(let table):
                if let url = URL(string: table) {
                    Link("View the published classification", destination: url)
                        .font(.system(size: 12, weight: .medium))
                }
            case nil:
                EmptyView()
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(Palette.muted)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func argument(_ title: String, _ coverage: SearchCoverage) -> some View {
        DisclosureGroup(title) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(coverage.stoppingBound?.argument ?? [], id: \.self) { step in
                    Text(step).textSelection(.enabled)
                }
            }
            .padding(.top, 6)
        }
    }

    private func solutionDetails(_ solution: ScoredSolution, primes: [Int]) -> some View {
        let triple = solution.triple
        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("Selected solution")
                    .font(.system(size: 15, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button("See its curve") { openWindow(id: SolutionCurveView.windowID, value: triple) }
                    .controlSize(.small)
                    .help("Turn this sum into an elliptic curve")
            }
            Text("\(triple.a) + \(triple.b) = \(triple.c)")
                .font(.system(size: 27, weight: .medium, design: .serif))
                .textSelection(.enabled)

            ForEach(Array(zip(["a", "b", "c"], [triple.a, triple.b, triple.c])), id: \.0) { name, value in
                detailRow("\(name) factors", IntegerSearch.factors(value, in: primes))
            }

            Divider()
            detailRow("Greatest common divisor", IntegerSearch.gcd(triple.a, triple.b).formatted())
            detailRow("rad(abc)", solution.radicalText)
            detailRow("Quality", solution.qualityText)
            Text(solution.isHit
                 ? "c is larger than rad(abc), the product of the distinct primes involved. That is unusual among coprime sums."
                 : "c is no larger than rad(abc), the product of the distinct primes involved. Most coprime sums are like this.")
                .font(.system(size: 12))
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .modifier(Panel())
    }

    private func detailRow(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(name)
                .font(.system(size: 12))
                .foregroundStyle(Palette.muted)
            Spacer(minLength: 0)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }
}

@MainActor
private final class WorkspacePresentation: ObservableObject {
    @Published var comparison: ComparisonLaunch?
    @Published var display = SolutionDisplay.table
    @Published var checkingSum = false
    @Published var sortOrder = [KeyPathComparator(\ScoredSolution.c)]
}

private enum SolutionDisplay: String, CaseIterable, Identifiable {
    case table = "Table"
    case chart = "Chart"

    var id: Self { self }
}

@MainActor
final class ReportExportState: ObservableObject {
    @Published var document: EvidenceDocument?
    @Published var isPresenting = false
    @Published var error: String?
    private(set) var contentType = UTType.plainText
    private(set) var filename: String?

    /// Uses the exporter's default filename when `filename` is nil.
    func present(_ document: EvidenceDocument, as contentType: UTType = .plainText, named filename: String? = nil) {
        self.document = document
        self.contentType = contentType
        self.filename = filename
        isPresenting = true
    }
}

struct ReportExporter: ViewModifier {
    @ObservedObject var state: ReportExportState
    let filename: String

    func body(content: Content) -> some View {
        content
            .fileExporter(isPresented: $state.isPresenting, document: state.document,
                          contentType: state.contentType, defaultFilename: state.filename ?? filename) { outcome in
                if case .failure(let error) = outcome, (error as NSError).code != NSUserCancelledError {
                    state.error = error.localizedDescription
                }
            }
            .alert("Couldn’t export", isPresented: Binding(
                get: { state.error != nil },
                set: { value in if !value { state.error = nil } }
            )) {
                Button("OK", role: .cancel) { state.error = nil }
            } message: {
                Text(state.error ?? "")
            }
    }
}

struct Panel: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.line) }
    }
}

/// The main action in each window.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Palette.onAction)
            .padding(.horizontal, 14)
            .frame(minHeight: 30)
            .background(Palette.action, in: RoundedRectangle(cornerRadius: 7))
            .contentShape(RoundedRectangle(cornerRadius: 7))
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
    }
}

/// A highlighted data point.
struct DataDot: View {
    var body: some View {
        Circle().fill(Palette.mark)
            .frame(width: 8, height: 8)
    }
}

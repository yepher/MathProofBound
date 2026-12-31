import SwiftUI

enum Palette {
    static let accent = adaptive(0x3055C4, 0xACBDFF)
    static let action = adaptive(0x3055C4, 0x4662DE)
    static let canvas = adaptive(0xF3F5FA, 0x151922)
    static let panel = adaptive(0xFFFFFF, 0x1F2531)
    static let line = adaptive(0xDFE5F1, 0x394255)
    static let equation = adaptive(0xEEF1FF, 0x293657)
    static let ink = adaptive(0x172039, 0xF1F4FC)
    static let muted = adaptive(0x4E5C76, 0xB6C2D8)
    static let success = adaptive(0x176049, 0x91E2C3)
    static let successSurface = adaptive(0xE9F6F0, 0x233D37)
    static let warning = adaptive(0x865110, 0xF4C686)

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
        VStack(alignment: .leading, spacing: 18) {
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
        .padding(.top, 18)
        .padding(.bottom, 18)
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
        HStack(alignment: .center, spacing: 13) {
            Image(systemName: "checkmark.square")
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .frame(width: 42, height: 42)
                .background(Palette.equation, in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text("Integer triple search")
                    .font(.system(size: 27, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("Find positive integers that add up using only the primes you allow.")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.muted)
            }

            Spacer(minLength: 10)

            Button {
                openWindow(id: MathBridgeView.windowID)
            } label: {
                Label("Math Bridge", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .fixedSize()

            Button {
                openWindow(id: FirstSearchWalkthrough.windowID)
            } label: {
                Label("Walk me through it", systemImage: "play.circle")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .fixedSize()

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
                    .font(.system(size: 30, weight: .medium, design: .serif))
                    .foregroundStyle(Palette.accent)
                    .padding(.horizontal, 15)
                    .frame(height: 62)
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

            if let issue = model.issue {
                Label(issue, systemImage: "exclamationmark.circle")
                    .foregroundStyle(Palette.warning)
                    .accessibilityAddTraits(.updatesFrequently)
            } else {
                Text("Searches positive, coprime triples. Each pair appears once, with a ≤ b.")
                    .foregroundStyle(Palette.muted)
            }
        }
        .font(.system(size: 12))
        .padding(15)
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
                .buttonStyle(.borderedProminent)
                .tint(Palette.action)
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

                    Button {
                        reportExport.document = EvidenceDocument(result: result)
                        reportExport.isPresenting = true
                    } label: {
                        Label("Export report", systemImage: "square.and.arrow.up")
                    }
                    .controlSize(.small)
                }

                if model.inProgress {
                    updateNotice("Searching… Showing the last completed results.")
                } else if model.hasUnrunChanges {
                    updateNotice("Inputs changed. Run the search to update these results.")
                }

                solutionsTable(result)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .modifier(Panel())

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    coverage(result)
                    if let triple = model.selection {
                        solutionDetails(triple, primes: result.parameters.primes)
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
            Table(result.solutions, selection: $model.selection) {
                TableColumn("a") { triple in number(triple.a) }
                TableColumn("b") { triple in number(triple.b) }
                TableColumn("c (total)") { triple in number(triple.c, emphasized: true) }
            }
            .tableStyle(.inset(alternatesRowBackgrounds: false))
            .scrollContentBackground(.hidden)
            .background(Palette.canvas, in: RoundedRectangle(cornerRadius: 8))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line) }
            .accessibilityLabel("Solutions, sorted by total")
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
                detailRow("Stopping cutoff", bound.cutoff.formatted())
            }
            Divider()

            coverageDetails(result.coverage)
        }
        .padding(14)
        .modifier(Panel())
        .accessibilityElement(children: .contain)
    }

    private func coverageBadge(_ result: SearchResult) -> some View {
        let title: String
        if case .complete = result.coverage {
            title = "All solutions verified"
        } else {
            title = "Complete through c = \(result.parameters.cutoff.formatted())"
        }

        return Label(title, systemImage: "checkmark.circle.fill")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Palette.success)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 9)
            .padding(.horizontal, 9)
            .background(Palette.successSurface, in: RoundedRectangle(cornerRadius: 7))
    }

    @ViewBuilder
    private func coverageDetails(_ coverage: SearchCoverage) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            switch coverage {
            case .complete(let bound):
                Text("Every solution lies within the stopping cutoff. The search matches the independently established count of \(bound.solutionCount).")
            case .belowStoppingCutoff(let bound):
                Text("Search through c = \(bound.cutoff.formatted()) to verify the full list for these primes.")
                Button("Search to stopping cutoff") { model.runToStoppingCutoff() }
                    .disabled(model.hasUnrunChanges || model.inProgress)
            case .bounded:
                Text("A stopping rule is needed to verify the full list for these primes.")
            case .boundMismatch:
                Label("Global verification withheld", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Palette.warning)
                Text("The computed result disagrees with the stopping rule.")
            }

            switch coverage.stoppingBound?.source {
            case .twoPrimes(let derivation):
                DisclosureGroup("Why this cutoff holds") {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(derivation.argument, id: \.self) { step in
                            Text(step).textSelection(.enabled)
                        }
                    }
                    .padding(.top, 6)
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

    private func solutionDetails(_ triple: Triple, primes: [Int]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("Selected solution")
                .font(.system(size: 15, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text("\(triple.a) + \(triple.b) = \(triple.c)")
                .font(.system(size: 27, weight: .medium, design: .serif))
                .textSelection(.enabled)

            ForEach(Array(zip(["a", "b", "c"], [triple.a, triple.b, triple.c])), id: \.0) { name, value in
                detailRow("\(name) factors", IntegerSearch.factors(value, in: primes))
            }

            Divider()
            detailRow("Greatest common divisor", IntegerSearch.gcd(triple.a, triple.b).formatted())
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
}

@MainActor
final class ReportExportState: ObservableObject {
    @Published var document: EvidenceDocument?
    @Published var isPresenting = false
    @Published var error: String?
}

struct ReportExporter: ViewModifier {
    @ObservedObject var state: ReportExportState
    let filename: String

    func body(content: Content) -> some View {
        content
            .fileExporter(isPresented: $state.isPresenting, document: state.document,
                          contentType: .plainText, defaultFilename: filename) { outcome in
                if case .failure(let error) = outcome, (error as NSError).code != NSUserCancelledError {
                    state.error = error.localizedDescription
                }
            }
            .alert("Couldn’t export report", isPresented: Binding(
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

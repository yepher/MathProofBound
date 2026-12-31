import SwiftUI

struct CompareCutoffsView: View {
    @StateObject private var model: ComparisonModel
    @StateObject private var report = ReportExportState()
    @ObservedObject var saved: SavedWorkStore
    @Environment(\.dismiss) private var dismiss

    init(launch: ComparisonLaunch, saved: SavedWorkStore) {
        _model = StateObject(wrappedValue: ComparisonModel(launch: launch))
        self.saved = saved
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Compare cutoffs")
                        .font(.system(size: 23, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Allowed primes: \(model.primeText)")
                        .foregroundStyle(Palette.muted)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            controls

            if let issue = model.issue {
                Label(issue, systemImage: "exclamationmark.circle")
                    .foregroundStyle(Palette.warning)
            }

            if let comparison = model.comparison {
                comparisonContent(comparison)
            } else if model.inProgress {
                ProgressView("Comparing the two ranges…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView("Compare two completed searches", systemImage: "rectangle.split.2x1",
                                       description: Text("Enter a different cutoff to see which solutions and evidence change."))
            }
        }
        .padding(21)
        .frame(width: 710, height: 575)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
        .modifier(ReportExporter(state: report, filename: "MathProofBound cutoff comparison"))
        .task {
            if model.launch.runOnOpen && model.comparison == nil { model.run() }
        }
        .onDisappear { model.cancel() }
    }

    private var controls: some View {
        HStack(alignment: .bottom, spacing: 15) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Starting cutoff").font(.system(size: 12, weight: .semibold))
                Text(model.launch.reference.cutoff.formatted())
                    .monospacedDigit()
                    .frame(height: 24, alignment: .leading)
                    .accessibilityLabel("Starting cutoff \(model.launch.reference.cutoff.formatted())")
            }
            .frame(width: 130, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                Text("Compare with c").font(.system(size: 12, weight: .semibold))
                TextField("Compare with c", text: $model.otherCutoff)
                    .labelsHidden()
                    .font(.system(size: 14, design: .monospaced))
                    .disabled(model.inProgress)
                    .onSubmit { model.run() }
            }

            if model.inProgress {
                Button("Cancel comparison") { model.cancel() }
            } else {
                Button("Compare") { model.run() }
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.action)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(13)
        .modifier(Panel())
    }

    private func comparisonContent(_ comparison: SearchComparison) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.inProgress || model.hasUnrunChanges {
                Label("Showing the last completed comparison.", systemImage: "clock")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.warning)
            }

            HStack(spacing: 11) {
                summary("Lower cutoff", comparison.lower)
                summary("Higher cutoff", comparison.higher)
            }

            HStack {
                let added = comparison.added.count
                Text(added == 1 ? "1 additional solution" : "\(added.formatted()) additional solutions")
                    .font(.system(size: 16, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                let item = SavedWork(comparison: comparison)
                Button { saved.save(item) } label: {
                    Label(saved.contains(item) ? "Saved" : "Save comparison",
                          systemImage: saved.contains(item) ? "bookmark.fill" : "bookmark")
                }
                .disabled(saved.contains(item))
                Button {
                    report.document = EvidenceDocument(text: comparison.report)
                    report.isPresenting = true
                } label: {
                    Label("Export both runs", systemImage: "square.and.arrow.up")
                }
            }
            .controlSize(.small)

            if comparison.added.isEmpty {
                ContentUnavailableView("No additional solutions in this range",
                                       systemImage: "equal.circle",
                                       description: Text("Compare the coverage above to see what each run establishes."))
            } else {
                Table(comparison.added) {
                    TableColumn("a") { value in Text(value.a.formatted()).monospacedDigit() }
                    TableColumn("b") { value in Text(value.b.formatted()).monospacedDigit() }
                    TableColumn("c (total)") { value in Text(value.c.formatted()).monospacedDigit() }
                }
                .tableStyle(.inset(alternatesRowBackgrounds: false))
                .scrollContentBackground(.hidden)
                .modifier(Panel())
                .accessibilityLabel("Additional solutions found between these cutoffs")
            }
        }
    }

    private func summary(_ title: String, _ result: SearchResult) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted)
            Text("c ≤ \(result.parameters.cutoff.formatted())")
                .font(.system(size: 22, weight: .semibold, design: .monospaced))
            Text(result.solutions.count == 1 ? "1 solution" : "\(result.solutions.count.formatted()) solutions")
                .font(.system(size: 13))
            Label(result.coverage.reportLabel,
                  systemImage: result.coverage.verifiesAll ? "checkmark.seal.fill" : "checkmark.circle")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(result.coverage.verifiesAll ? Palette.success : Palette.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .modifier(Panel())
        .accessibilityElement(children: .combine)
    }
}

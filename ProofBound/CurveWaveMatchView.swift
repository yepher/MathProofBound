import Charts
import SwiftUI

@MainActor
final class CurveWaveMatchModel: ObservableObject {
    /// The chart shows the first primes only, so that individual marks stay readable.
    static let chartedPrimes = 40

    @Published var curve = CurveWavePair.all[0] { didSet { if curve != oldValue { update() } } }
    @Published var wave = CurveWavePair.all[0] { didSet { if wave != oldValue { update() } } }
    @Published private(set) var comparison: CurveWaveComparison?
    @Published private(set) var revealed = chartedPrimes
    @Published private(set) var playing = false
    @Published var selection: Int?

    private var work: Task<Void, Never>?
    private var playback: Task<Void, Never>?

    var charted: [PrimeComparison] {
        Array((comparison?.rows ?? []).prefix(Self.chartedPrimes))
    }

    func update() {
        stop()
        work?.cancel()
        selection = nil
        let (curve, wave) = (curve, wave)
        work = Task {
            let result = await Task.detached(priority: .userInitiated) {
                CurveWaveComparison(curve: curve, wave: wave)
            }.value
            if !Task.isCancelled { comparison = result }
        }
    }

    func useMatchingWave() { wave = curve }

    func play() {
        stop()
        revealed = 0
        playing = true
        playback = Task { [weak self] in
            for count in 1...Self.chartedPrimes {
                do {
                    try await Task.sleep(for: .milliseconds(140))
                } catch { return }
                guard let self, !Task.isCancelled else { return }
                self.revealed = count
            }
            self?.playing = false
        }
    }

    func stop() {
        playback?.cancel()
        playback = nil
        playing = false
        revealed = Self.chartedPrimes
    }
}

struct CurveWaveMatchView: View {
    static let windowID = "math-proof-bound-curve-wave-match"

    @StateObject private var model = CurveWaveMatchModel()
    @StateObject private var report = ReportExportState()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            pickers
            if let comparison = model.comparison {
                verdict(comparison)
                HStack(alignment: .top, spacing: 14) {
                    chart
                    table(comparison)
                        .frame(width: 370)
                }
                Text(comparison.isIntendedPair ? CurveWaveComparison.scope
                     : "Primes that divide either level are left out, because the comparison does not apply there.")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ProgressView("Counting points…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(22)
        .frame(minWidth: 910, minHeight: 650)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
        .modifier(ReportExporter(state: report, filename: "MathProofBound curve and wave match"))
        .task { if model.comparison == nil { model.update() } }
        .onDisappear { model.stop() }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Curve and wave match")
                    .font(.system(size: 27, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("Compute two unrelated-looking lists of numbers, then compare them prime by prime.")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.muted)
            }
            Spacer(minLength: 10)
            Button {
                guard let comparison = model.comparison else { return }
                report.document = EvidenceDocument(text: comparison.evidenceReport)
                report.isPresenting = true
            } label: {
                Label("Export report", systemImage: "square.and.arrow.up")
            }
            .disabled(model.comparison == nil)
        }
    }

    private var pickers: some View {
        HStack(alignment: .top, spacing: 14) {
            choice("Curve", "Count its points modulo each prime", selection: $model.curve, label: \.equation)
            choice("Wave", "Multiply out its formula and read the coefficients", selection: $model.wave, label: \.waveFormula)
        }
    }

    private func choice(_ title: String, _ detail: String, selection: Binding<CurveWavePair>,
                        label: KeyPath<CurveWavePair, String>) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 15, weight: .semibold))
                .accessibilityHidden(true)
            Picker(title, selection: selection) {
                ForEach(CurveWavePair.all) { pair in
                    Text("Level \(pair.level):  \(pair[keyPath: label])").tag(pair)
                }
            }
            .labelsHidden()
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(Palette.muted)
        }
        .padding(13)
        .modifier(Panel())
    }

    private func verdict(_ comparison: CurveWaveComparison) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: comparison.matchesAll ? "checkmark.circle.fill" : "xmark.circle")
                .font(.system(size: 24))
                .foregroundStyle(comparison.matchesAll ? Palette.success : Palette.warning)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(comparison.headline)
                    .font(.system(size: 19, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(comparison.explanation)
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if !comparison.isIntendedPair {
                Button("Use the matching wave") { model.useMatchingWave() }
            }
        }
        .padding(13)
        .modifier(Panel())
    }

    private var chart: some View {
        let shown = Array(model.charted.prefix(model.revealed))
        let limit = Double((model.charted.flatMap { [abs($0.curveValue), abs($0.waveValue)] }.max() ?? 4) + 3)
        let last = Double((model.charted.last?.prime ?? 100) + 5)
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("First \(model.charted.count) primes compared")
                    .font(.system(size: 14, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    if model.playing { model.stop() } else { model.play() }
                } label: {
                    Label(model.playing ? "Show all" : "Play",
                          systemImage: model.playing ? "forward.end" : "play.circle")
                }
                .controlSize(.small)
            }
            HStack(spacing: 14) {
                legend("Curve: p + 1 − points") { curveMark }
                legend("Wave: coefficient of qᵖ") { waveMark }
            }
            Chart {
                RuleMark(y: .value("Zero", 0))
                    .foregroundStyle(Palette.muted.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .accessibilityHidden(true)
                if let row = shown.first(where: { $0.prime == model.selection }) {
                    RuleMark(x: .value("Selected prime", row.prime))
                        .foregroundStyle(Palette.muted)
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            Text("p = \(row.prime): curve \(row.curveValue), wave \(row.waveValue)")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .padding(5)
                                .background(Palette.selection, in: RoundedRectangle(cornerRadius: 5))
                        }
                }
                ForEach(shown) { row in
                    PointMark(x: .value("Prime", row.prime), y: .value("Value", row.waveValue))
                        .symbol { waveMark }
                        .accessibilityLabel("Prime \(row.prime), wave")
                    PointMark(x: .value("Prime", row.prime), y: .value("Value", row.curveValue))
                        .symbol { curveMark }
                        .accessibilityLabel("Prime \(row.prime), curve")
                }
            }
            .chartXScale(domain: 0...last)
            .chartYScale(domain: -limit...limit)
            .chartXSelection(value: Binding(
                get: { model.selection },
                set: { value in model.selection = value.flatMap(nearestPrime) }
            ))
            .chartXAxisLabel("Prime p")
            .chartXAxis { axis(.bottom) }
            .chartYAxis { axis(.leading) }
        }
        .padding(13)
        .modifier(Panel())
    }

    private func axis(_ position: AxisMarkPosition) -> some AxisContent {
        AxisMarks(position: position) { _ in
            AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(Palette.line)
            AxisValueLabel()
        }
    }

    private func nearestPrime(_ value: Int) -> Int? {
        model.charted.min { abs($0.prime - value) < abs($1.prime - value) }?.prime
    }

    private var curveMark: some View {
        DataDot()
    }

    private var waveMark: some View {
        Circle().strokeBorder(Palette.ink, lineWidth: 1.5).frame(width: 14, height: 14)
    }

    private func legend(_ text: String, @ViewBuilder mark: () -> some View) -> some View {
        HStack(spacing: 5) {
            mark().accessibilityHidden(true)
            Text(text).font(.system(size: 12)).foregroundStyle(Palette.muted)
        }
    }

    private func table(_ comparison: CurveWaveComparison) -> some View {
        Table(comparison.rows, selection: $model.selection) {
            TableColumn("Prime") { row in value(row.prime) }
                .width(min: 42, ideal: 52)
            TableColumn("Points") { row in value(row.pointCount) }
                .width(min: 42, ideal: 52)
            TableColumn("Curve") { row in value(row.curveValue) }
                .width(min: 42, ideal: 52)
            TableColumn("Wave") { row in value(row.waveValue) }
                .width(min: 42, ideal: 52)
            TableColumn("Match") { row in
                Image(systemName: row.matches ? "checkmark" : "xmark")
                    .foregroundStyle(row.matches ? Palette.success : Palette.warning)
                    .accessibilityLabel(row.matches ? "Match" : "No match")
            }
            .width(min: 40, ideal: 44)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: false))
        .scrollContentBackground(.hidden)
        .modifier(Panel())
        .accessibilityLabel("Curve and wave values at each prime")
    }

    private func value(_ number: Int) -> some View {
        Text(number.formatted()).font(.system(size: 13, design: .monospaced))
    }
}

import SwiftUI
import UniformTypeIdentifiers

@MainActor
private final class MathBridgeModel: ObservableObject {
    @Published var aText = String(CurveInput.example.a)
    @Published var bText = String(CurveInput.example.b)
    @Published var primeText = String(CurveInput.example.prime)
    @Published private(set) var result = MathBridge.compute(.example)
    @Published private(set) var stage: MathBridgeStage = .curve
    @Published private(set) var issue: String?
    @Published private(set) var playing = false

    private var playback: Task<Void, Never>?

    var inputsChanged: Bool {
        [aText, bText, primeText] != [String(result.input.a), String(result.input.b), String(result.input.prime)]
    }

    func compute() {
        stop()
        do {
            result = MathBridge.compute(try CurveInput(aText: aText, bText: bText, primeText: primeText))
            issue = nil
        } catch {
            issue = error.localizedDescription
        }
    }

    /// Shows the same curve at a prime where it breaks.
    func visit(_ prime: Int) {
        aText = String(result.input.a)
        bText = String(result.input.b)
        primeText = String(prime)
        compute()
    }

    func select(_ next: MathBridgeStage) {
        stop()
        stage = next
    }

    func play() {
        stop()
        stage = .curve
        playing = true
        playback = Task { [weak self] in
            for next in MathBridgeStage.allCases.dropFirst() {
                do {
                    try await Task.sleep(for: .seconds(2.2))
                } catch { return }
                guard let self, !Task.isCancelled else { return }
                self.stage = next
            }
            self?.playing = false
        }
    }

    func stop() {
        playback?.cancel()
        playback = nil
        playing = false
    }
}

private struct BridgeStageCard: View {
    let stage: MathBridgeStage
    let result: MathBridgeResult
    var selected = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Image(systemName: stage.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                Spacer(minLength: 2)
                Text("0\(stage.rawValue + 1)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(Palette.muted)
            }
            Text(stage.title)
                .font(.system(size: 15, weight: .semibold))
            Text(result.nodeValue(stage))
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(Palette.muted)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(minHeight: 27, alignment: .topLeading)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? Palette.selection : Palette.panel, in: RoundedRectangle(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? Palette.accent : Palette.line) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct BridgeImage: FileDocument {
    static var readableContentTypes: [UTType] { [.png] }
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor
private final class DiagramExport: ObservableObject {
    @Published var file: BridgeImage?
    @Published var presented = false
    @Published var error: String?

    func prepare(_ result: MathBridgeResult) {
        let view = VStack(alignment: .leading, spacing: 16) {
            Text("MathProofBound · Math Bridge").font(.system(size: 28, weight: .semibold))
            Text("\(result.input.equation)   ·   p = \(result.input.prime)")
                .font(.system(size: 18, design: .monospaced))
            HStack(spacing: 11) {
                ForEach(MathBridgeStage.allCases) { stage in
                    BridgeStageCard(stage: stage, result: result)
                    if stage != .eulerFactor {
                        Image(systemName: "arrow.right").foregroundStyle(Palette.muted)
                    }
                }
            }
            Text("Local arithmetic normalization · T = p⁻ˢ · Euler denominator: \(result.eulerDenominator)")
                .font(.system(size: 14))
            Text("The evidence report links the global Lean statements and records their application conditions.")
                .font(.system(size: 13))
                .foregroundStyle(Palette.muted)
        }
        .padding(26)
        .frame(width: 940)
        .foregroundStyle(Palette.ink)
        .background(Palette.canvas)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let cg = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
            error = "The diagram could not be rendered."
            return
        }
        file = BridgeImage(data: data)
        presented = true
    }
}

struct MathBridgeView: View {
    static let windowID = "math-proof-bound-bridge"

    @StateObject private var model = MathBridgeModel()
    @StateObject private var report = ReportExportState()
    @StateObject private var diagram = DiagramExport()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                header
                inputs
                route
                stageDetail
                sources
            }
            .padding(22)
            .frame(maxWidth: 1140)
            .frame(maxWidth: .infinity)
        }
        .frame(minWidth: 910, minHeight: 650)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: model.stage)
        .modifier(ReportExporter(state: report, filename: "MathProofBound math bridge report"))
        .fileExporter(isPresented: $diagram.presented, document: diagram.file, contentType: .png,
                      defaultFilename: "MathProofBound bridge diagram") { outcome in
            if case .failure(let error) = outcome, (error as NSError).code != NSUserCancelledError {
                diagram.error = error.localizedDescription
            }
        }
        .alert("Couldn’t export diagram", isPresented: Binding(
            get: { diagram.error != nil },
            set: { value in if !value { diagram.error = nil } }
        )) {
            Button("OK", role: .cancel) { diagram.error = nil }
        } message: {
            Text(diagram.error ?? "")
        }
        .onDisappear { model.stop() }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Math Bridge")
                    .font(.system(size: 27, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("Follow one elliptic curve from finite-field points to a local L-factor.")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.muted)
            }
            Spacer(minLength: 10)
            Button {
                openWindow(id: CurveWaveMatchView.windowID)
            } label: {
                Label("See the match", systemImage: "waveform.path")
            }
            Menu {
                Button("Evidence report") {
                    report.document = EvidenceDocument(text: model.result.evidenceReport)
                    report.isPresenting = true
                }
                Button("Diagram image (PNG)") { diagram.prepare(model.result) }
            } label: {
                Label("Export", systemImage: "square.and.arrow.up")
            }
            .menuStyle(.borderedButton)
            .fixedSize()
            .disabled(model.inputsChanged)
        }
    }

    private var inputs: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 15) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Curve over the rationals")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.muted)
                    Text("y² = x³ + Ax + B")
                        .font(.system(size: 23, design: .serif))
                }
                Spacer(minLength: 8)
                numberInput("A", text: $model.aText)
                numberInput("B", text: $model.bText)
                numberInput("Prime p", text: $model.primeText)
                Button("Compute bridge") { model.compute() }
                    .buttonStyle(PrimaryButtonStyle())
                    .controlSize(.large)
            }
            if let issue = model.issue {
                Label(issue, systemImage: "exclamationmark.circle")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.warning)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            if model.inputsChanged {
                Text("Diagram shows the last completed computation.")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.muted)
            }
        }
        .padding(13)
        .modifier(Panel())
    }

    private func numberInput(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 12, weight: .semibold))
                .accessibilityHidden(true)
            TextField(title, text: text)
                .font(.system(size: 14, design: .monospaced))
                .textFieldStyle(.roundedBorder)
                .frame(width: 98)
                .controlSize(.large)
                .onSubmit { model.compute() }
        }
    }

    private var route: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("\(model.result.input.equation)  ·  p = \(model.result.input.prime)")
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                Spacer()
                Button {
                    if model.playing { model.stop() } else { model.play() }
                } label: {
                    Label(model.playing ? "Stop playback" : "Play bridge",
                          systemImage: model.playing ? "stop.circle" : "play.circle")
                }
                .disabled(model.inputsChanged)
            }

            HStack(alignment: .top, spacing: 8) {
                ForEach(MathBridgeStage.allCases) { stage in
                    Button { model.select(stage) } label: {
                        BridgeStageCard(stage: stage, result: model.result, selected: model.stage == stage)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(model.stage == stage ? .isSelected : [])
                    if stage != .eulerFactor {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 11))
                            .foregroundStyle(Palette.muted)
                            .padding(.top, 40)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
    }

    private var stageDetail: some View {
        HStack(alignment: .top, spacing: 17) {
            VStack(alignment: .leading, spacing: 10) {
                Text(model.stage.domain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.muted)
                if let broken = model.result.broken { brokenText(broken.kind) } else { detailText }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)

            visual
                .frame(width: 290)
                .padding(.horizontal, 9)
                .background(Palette.canvas, in: RoundedRectangle(cornerRadius: 10))
        }
        .padding(15)
        .modifier(Panel())
    }

    @ViewBuilder
    private var detailText: some View {
        let result = model.result
        switch model.stage {
        case .curve:
            detailTitle("Count points over the finite field")
            formula("\(result.points.count) affine + 1 at infinity = \(result.pointCount)")
            paragraph("For each x, match its right-hand side with the squares modulo \(result.input.prime). Each match is one affine point.")
            paragraph("Δ = \(result.input.discriminant). Its residue at \(result.input.prime) is nonzero, so this model has good reduction here.")
            if let prime = result.input.brokenPrimes.first {
                Button("See it break at \(prime)") { model.visit(prime) }
            }
        case .frobenius:
            detailTitle("Turn the count into a polynomial")
            formula("aₚ = \(result.input.prime) + 1 − \(result.pointCount) = \(result.trace)")
            formula("P(X) = \(result.frobeniusPolynomial)")
            paragraph("The count gives the trace. The determinant is p. The plotted roots α and β are a complex embedding of the Frobenius eigenvalues.")
        case .symmetricSquare:
            detailTitle("Go from two dimensions to three")
            formula("α, β  →  α², αβ, β²")
            formula("P₂(X) = \(result.squarePolynomial)")
            paragraph("Using α + β = aₚ and αβ = p, the new trace is aₚ² − p = \(result.squareTrace). The plotted points are the three weights, counted with multiplicity.")
        case .eulerFactor:
            detailTitle("Build a local Euler factor")
            formula("D(T) = \(result.eulerDenominator)")
            formula("T = p⁻ˢ,    Lₚ(s) = 1 / D(T)")
            paragraph("The reciprocal of the reversed polynomial gives the local factor in arithmetic normalization. This computes the contribution at the selected prime.")
        }
    }

    @ViewBuilder
    private func brokenText(_ kind: CurveBreak) -> some View {
        let result = model.result
        let p = result.input.prime
        switch model.stage {
        case .curve:
            detailTitle("The curve breaks at \(p)")
            Label(kind.name, systemImage: "xmark.circle")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.warning)
            formula("\(result.points.count) affine + 1 at infinity = \(result.pointCount)")
            paragraph(kind.explanation(at: p))
            paragraph("The ring marks the spot. This happens because \(p) divides the discriminant, \(result.input.discriminant).")
            sourceLink("Read about exceptional primes in the guide", BridgeReferences.exceptionalPrimes)
                .font(.system(size: 13, weight: .medium))
        case .frobenius:
            detailTitle("The count still leaves a number")
            formula("aₚ = \(p) + 1 − \(result.pointCount) = \(result.trace)")
            formula("Factor: \(kind.factor)")
            paragraph(kind == .cusp
                ? "At a smooth prime this factor has degree 2, one for each Frobenius eigenvalue. At a cusp neither is left, so the factor is just 1."
                : "At a smooth prime this factor has degree 2, one for each Frobenius eigenvalue. Here only one is left, \(result.trace == 1 ? "1" : "−1"). The dashed circle shows where a smooth prime’s pair would sit.")
        case .symmetricSquare:
            detailTitle(kind == .cusp ? "The app stops here" : "Square what’s left")
            if kind == .cusp {
                paragraph(MathBridgeResult.cuspNote)
            } else {
                formula("P₂(X) = \(result.squarePolynomial)")
                paragraph("A smooth prime gives three weights. At a crossing only one is left. It is the square of \(result.trace == 1 ? "1" : "−1"), so it is 1 for both kinds of crossing.")
            }
        case .eulerFactor:
            detailTitle(kind == .cusp ? "The app stops here" : "Build a local Euler factor")
            if kind == .cusp {
                paragraph(MathBridgeResult.cuspNote)
            } else {
                formula("D(T) = \(result.eulerDenominator)")
                formula("T = p⁻ˢ,    Lₚ(s) = 1 / D(T)")
                paragraph("This is the symmetric square’s factor. It has degree 1 here, and degree 3 at a smooth prime.")
            }
        }
    }

    @ViewBuilder
    private var visual: some View {
        let result = model.result
        switch model.stage {
        case .curve:
            CurvePointPlot(prime: result.input.prime, points: result.points, ringed: result.broken?.point)
        case .frobenius:
            SpectrumPlot(roots: result.eigenvalues, radius: sqrt(Double(result.input.prime)))
        case .symmetricSquare:
            SpectrumPlot(roots: result.squareEigenvalues, radius: Double(result.input.prime))
        case .eulerFactor:
            VStack(spacing: 9) {
                Text("Exact local factor at s = 2")
                    .font(.system(size: 13, weight: .semibold))
                Text(result.eulerAtTwo)
                    .font(.system(size: 33, weight: .medium, design: .serif))
                    .foregroundStyle(Palette.accent)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 180)
        }
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("Applying the global theorem", systemImage: "link")
                .font(.system(size: 15, weight: .semibold))
            paragraph("The local steps use exact point counts and polynomial identities. For a global lift, check the rank-two automorphic input, the local parameter match, and the normalization required in the Lean statement.")
            HStack(spacing: 16) {
                sourceLink("Worked math guide", BridgeReferences.guide + "#5-functoriality-operations-survive-translation")
                sourceLink("Lean symmetric-power statement", BridgeReferences.symmetricPower)
                sourceLink("Lean functoriality assembly", BridgeReferences.functoriality)
            }
            .font(.system(size: 12, weight: .medium))
        }
        .padding(13)
        .modifier(Panel())
    }

    private func sourceLink(_ title: String, _ address: String) -> some View {
        Group {
            if let url = URL(string: address) { Link(title, destination: url) }
        }
    }

    private func detailTitle(_ text: String) -> some View {
        Text(text).font(.system(size: 21, weight: .semibold))
            .accessibilityAddTraits(.isHeader)
    }

    private func formula(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 16, weight: .medium, design: .monospaced))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Palette.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

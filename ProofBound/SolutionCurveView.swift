import SwiftUI

struct SolutionCurveView: View {
    static let windowID = "math-proof-bound-solution-curve"
    static let example = Triple(a: 5, b: 27)

    let triple: Triple

    var body: some View {
        if let curve = SolutionCurve(a: triple.a, b: triple.b) {
            SolutionCurveContent(curve: curve).id(triple)
        } else {
            ContentUnavailableView("No curve for this sum", systemImage: "point.topleft.down.to.point.bottomright.curvepath",
                                   description: Text("Choose a solution in the main window."))
                .frame(minWidth: 500, minHeight: 300)
        }
    }
}

struct SolutionCurveContent: View {
    @State private var curve: SolutionCurve
    @State private var prime: Int
    @State private var match: SolutionCurve.WaveMatch?
    @State private var swappedMatch: SolutionCurve.WaveMatch?
    @State private var ownWave: SolutionWave?
    @State private var comparing = true
    @State private var buildingWave = true
    @State private var changesOneNumber = false
    @StateObject private var export = ReportExportState()
    @Environment(\.openWindow) private var openWindow

    init(curve: SolutionCurve, prime: Int? = nil) {
        _curve = State(initialValue: curve)
        _prime = State(initialValue: prime ?? curve.brokenPrimes.first { $0 <= SolutionCurve.primeLimit } ?? 5)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                HStack(alignment: .top, spacing: 16) {
                    VStack(spacing: 16) {
                        primes
                        wave
                    }
                    detail
                }
                waveOfItsOwn
                HStack(alignment: .top, spacing: 16) {
                    size
                    fermat
                }
            }
            .padding(22)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
        .frame(minWidth: 840, minHeight: 560)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
        .modifier(ReportExporter(state: export, filename: "MathProofBound solution curve"))
        .task(id: curve) {
            comparing = true
            let curve = curve
            let found = await Task.detached(priority: .userInitiated) { (curve.waveMatch(), curve.swapped.waveMatch()) }.value
            guard !Task.isCancelled else { return }
            (match, swappedMatch) = found
            comparing = false
        }
        .task(id: curve) {
            buildingWave = true
            let built = await SolutionWave.build(for: curve)
            guard !Task.isCancelled else { return }
            ownWave = built
            buildingWave = false
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("The curve of \(curve.sum)")
                    .font(.system(size: 25, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if curve.a != curve.b {
                    Button("Swap a and b") { curve = curve.swapped }
                        .help("Adding in the other order gives a sister curve")
                }
                Button {
                    export.present(EvidenceDocument(text: curve.evidenceReport(wave: ownWave)))
                } label: {
                    Label("Export report", systemImage: "square.and.arrow.up")
                }
                .disabled(buildingWave)
            }
            Text(curve.equation)
                .font(.system(size: 25, weight: .medium, design: .serif))
                .foregroundStyle(Palette.onEquation)
                .textSelection(.enabled)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(Palette.equation, in: RoundedRectangle(cornerRadius: 8))
            paragraph("Every sum a + b = c has a curve like this, called its Frey curve. It crosses the x-axis at 0, a, and −b. The gaps between those three points are exactly a, b, and c.")
        }
    }

    private var primes: some View {
        VStack(alignment: .leading, spacing: 11) {
            heading("Which primes break it?")
            paragraph(brokenSummary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 6)], spacing: 6) {
                ForEach(curve.shownPrimes, id: \.self) { chip($0) }
            }
            paragraph(SolutionCurve.twoNote)
        }
        .padding(15)
        .modifier(Panel())
    }

    private var brokenSummary: String {
        let broken = curve.brokenPrimes
        guard !broken.isEmpty else { return "No odd prime divides a, b, or c, so none of them breaks this curve." }
        let list = broken.map { $0.formatted() }.formatted(.list(type: .and))
        let large = broken.filter { $0 > SolutionCurve.primeLimit }
        let note = large.isEmpty ? "" : " Primes above \(SolutionCurve.primeLimit) are too large to draw here."
        return (broken.count == 1 ? "Only \(list), the odd prime that divides a, b, or c."
                : "Only \(list), the odd primes that divide a, b, or c.") + note
    }

    private func chip(_ value: Int) -> some View {
        let broken = curve.brokenPrimes.contains(value)
        let selected = value == prime
        return Button { prime = value } label: {
            HStack(spacing: 4) {
                if broken { Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).accessibilityHidden(true) }
                Text(String(value)).font(.system(size: 13, weight: broken ? .semibold : .regular, design: .monospaced))
            }
            .foregroundStyle(broken ? Palette.warning : Palette.ink)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(selected ? Palette.selection : Palette.canvas, in: RoundedRectangle(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(selected ? Palette.accent : Palette.line, lineWidth: selected ? 1.5 : 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Prime \(value)")
        .accessibilityValue(broken ? "Breaks the curve" : "Smooth")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var detail: some View {
        let reduction = curve.reduction(at: prime)
        return VStack(alignment: .leading, spacing: 11) {
            heading("Modulo \(prime)")
            Label(reduction.kind.map { "Broken: \($0.name.lowercased())" } ?? "Smooth", systemImage: reduction.broken == nil ? "checkmark.circle.fill" : "xmark.circle")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(reduction.broken == nil ? Palette.success : Palette.warning)
            CurvePointPlot(prime: prime, points: reduction.points, ringed: reduction.doublePoint)
            paragraph(curve.explanation(of: reduction))
            if reduction.doublePoint != nil {
                paragraph("The ring marks the double point.")
            }
            if let kind = reduction.kind {
                paragraph(kind.explanation(at: prime))
                if let url = URL(string: BridgeReferences.exceptionalPrimes) {
                    Link("Read about exceptional primes in the guide", destination: url).font(.system(size: 13, weight: .medium))
                }
            }
            Text("\(reduction.points.count) points + 1 at infinity = \(reduction.pointCount)")
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .textSelection(.enabled)
            if reduction.broken == nil {
                paragraph("The total is a multiple of 4 at every smooth odd prime, for every curve of this kind.")
            }
        }
        .padding(15)
        .modifier(Panel())
    }

    private var wave: some View {
        VStack(alignment: .leading, spacing: 9) {
            heading("Is it one of the built-in waves?")
            if comparing {
                ProgressView().controlSize(.small)
            } else if let match {
                Label("Yes. It matches the level \(match.level) wave", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.success)
                paragraph("They agree at all \(match.primeCount) primes compared, up to \(SolutionCurve.primeLimit). \(SolutionCurve.waveScope)")
                Button("Open Curve and Wave Match") { openWindow(id: CurveWaveMatchView.windowID) }
            } else {
                if let swappedMatch {
                    paragraph("Not in this order. Swap a and b, and it matches the app’s level \(swappedMatch.level) wave.")
                } else {
                    paragraph("Not one of the six whose formulas are stored in this app. Its own wave is below.")
                }
                paragraph(SolutionCurve.waveScope)
            }
        }
        .padding(15)
        .modifier(Panel())
    }

    private var waveOfItsOwn: some View {
        VStack(alignment: .leading, spacing: 11) {
            heading("Its own wave")
            if buildingWave {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    paragraph("Counting points to build the wave…")
                }
            } else if let ownWave {
                HStack(alignment: .top, spacing: 26) {
                    shape(of: ownWave)
                    symmetry(of: ownWave)
                }
            } else {
                paragraph("This curve’s wave has too high a level to build here. The level grows with the primes that divide a, b, and c.")
            }
        }
        .padding(15)
        .modifier(Panel())
    }

    private func shape(of wave: SolutionWave) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Level \(wave.level)").font(.system(size: 13, weight: .semibold))
            WaveShapePlot(shape: wave.shape)
            Text(wave.seriesText)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            paragraph("The app built this from the curve’s point counts. At a smooth prime p, the number in front of qᵖ is p + 1 minus the count. Broken primes give 1 or −1. The picture shows two repeats of the wave.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func symmetry(of wave: SolutionWave) -> some View {
        let test = changesOneNumber ? wave.changedTest : wave.test
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(test.passes ? "Passes the mirror test" : "Fails the mirror test",
                      systemImage: test.passes ? "checkmark.circle.fill" : "xmark.circle")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(test.passes ? Palette.success : Palette.warning)
                Spacer(minLength: 8)
                Toggle("Change one number", isOn: $changesOneNumber)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.system(size: 12))
            }
            WaveMirrorPlot(mirror: test.mirror, matches: test.passes)
            paragraph(changesOneNumber ? wave.changedText : wave.testText)
            paragraph("Point counts alone don’t promise this symmetry. The line is the wave, and the rings are its mirror image\(wave.sign == 1 ? "" : ", turned upside down"). In a true wave, every ring sits on the line. \(SolutionWave.scope)")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var size: some View {
        VStack(alignment: .leading, spacing: 9) {
            heading("Big curve, few broken primes")
            Text("16(abc)² = \(curve.discriminantText)")
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            paragraph("This number, the discriminant, grows with the sum. The list of broken primes doesn’t have to. A high-quality sum gives a curve with a large discriminant and only a few small broken primes.")
        }
        .padding(15)
        .modifier(Panel())
    }

    private var fermat: some View {
        VStack(alignment: .leading, spacing: 9) {
            heading("How this helped prove Fermat’s Last Theorem")
            paragraph("Fermat claimed that for positive whole numbers, two nth powers never add up to another nth power when n is more than 2. Gerhard Frey suggested that a counterexample would give a curve too strange to match any wave, and Ken Ribet proved it. Andrew Wiles, with Richard Taylor, then proved that curves of this kind always match one. So no counterexample can exist.")
            if let url = URL(string: "https://en.wikipedia.org/wiki/Frey_curve") {
                Link("About Frey curves", destination: url).font(.system(size: 13, weight: .medium))
            }
        }
        .padding(15)
        .modifier(Panel())
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 17, weight: .semibold))
            .accessibilityAddTraits(.isHeader)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Palette.muted)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
    }
}

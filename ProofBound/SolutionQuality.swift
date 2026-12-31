import Charts
import SwiftUI

/// A solution with its abc quality, log c / log rad(abc).
struct ScoredSolution: Identifiable, Sendable {
    var id: Triple { triple }
    let triple: Triple
    /// The distinct primes dividing a, b, and c, in ascending order.
    let radicalPrimes: [Int]
    let quality: Double

    var a: Int { triple.a }
    var b: Int { triple.b }
    var c: Int { triple.c }

    /// `primes` must include every prime divisor of the triple. Logs are summed because rad(abc) can exceed Int.
    init(_ triple: Triple, primes: [Int]) {
        self.triple = triple
        radicalPrimes = primes.filter { prime in
            [triple.a, triple.b, triple.c].contains { $0.isMultiple(of: prime) }
        }
        quality = log(Double(triple.c)) / radicalPrimes.reduce(0) { $0 + log(Double($1)) }
    }

    /// True when c is larger than rad(abc), which is what makes a solution an "abc hit".
    var isHit: Bool { quality > 1 }

    var equation: String { "\(a.formatted()) + \(b.formatted()) = \(c.formatted())" }
    var qualityText: String { quality.formatted(.number.precision(.fractionLength(3))) }

    var radicalText: String {
        let factors = radicalPrimes.map(String.init).joined(separator: " × ")
        var product = 1
        for prime in radicalPrimes {
            let (next, overflow) = product.multipliedReportingOverflow(by: prime)
            if overflow { return factors }
            product = next
        }
        return radicalPrimes.count == 1 ? factors : "\(factors) = \(product.formatted())"
    }
}

extension SearchResult {
    var hitCount: Int { scored.count(where: \.isHit) }
    var best: ScoredSolution? { scored.max { $0.quality < $1.quality } }

    var qualitySummary: String? {
        guard let best else { return nil }
        guard hitCount > 0 else { return "No solution here has quality above 1. The highest is \(best.qualityText)." }
        return "\(hitCount.formatted()) of \(scored.count.formatted()) above quality 1. Best: \(best.equation), at \(best.qualityText)."
    }
}

struct QualityChart: View {
    let solutions: [ScoredSolution]
    @Binding var selection: Triple?
    @StateObject private var pointer = QualityChartPointer()

    private var focused: ScoredSolution? {
        pointer.hovered ?? solutions.first { $0.id == selection }
    }

    var body: some View {
        let focused = focused
        VStack(alignment: .leading, spacing: 7) {
            Text(focused.map { "\($0.equation)   ·   quality \($0.qualityText)" } ?? "Point at a dot to see its solution.")
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            HStack(spacing: 14) {
                legend(isHit: true, "Above 1: c is larger than rad(abc)")
                legend(isHit: false, "1 or below")
            }

            Chart {
                RuleMark(y: .value("Quality", 1))
                    .foregroundStyle(Palette.muted)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                ForEach(solutions) { point in
                    PointMark(x: .value("Total c", point.c), y: .value("Quality", point.quality))
                        .symbol { dot(isHit: point.isHit) }
                        .accessibilityLabel(point.equation)
                        .accessibilityValue("Quality \(point.qualityText)")
                }
                if let focused {
                    PointMark(x: .value("Total c", focused.c), y: .value("Quality", focused.quality))
                        .symbol {
                            Circle().strokeBorder(Palette.ink, lineWidth: 2).frame(width: 16, height: 16)
                        }
                        .accessibilityHidden(true)
                }
            }
            .chartXScale(domain: 1...Double(max(20, (solutions.map(\.c).max() ?? 1) * 2)), type: .log)
            .chartYScale(domain: qualityRange)
            .chartXAxisLabel("Total c (each step is 10 times larger)")
            .chartYAxisLabel("Quality")
            .chartXAxis {
                AxisMarks(values: powersOfTen) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(Palette.line)
                    AxisValueLabel {
                        if let c = value.as(Double.self) { Text(Int(c).formatted()) }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(Palette.line)
                    AxisValueLabel()
                }
            }
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle().fill(.clear).contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active(let location): pointer.set(nearest(to: location, proxy, geometry))
                            case .ended: pointer.set(nil)
                            }
                        }
                        .onTapGesture { location in
                            if let point = nearest(to: location, proxy, geometry) { selection = point.id }
                        }
                }
            }
        }
        .padding(12)
        .background(Palette.canvas, in: RoundedRectangle(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line) }
    }

    private func legend(isHit: Bool, _ label: String) -> some View {
        HStack(spacing: 4) {
            dot(isHit: isHit)
            Text(label).font(.system(size: 11)).foregroundStyle(Palette.muted)
        }
        .accessibilityElement(children: .combine)
    }

    private func dot(isHit: Bool) -> some View {
        Group {
            if isHit { DataDot() } else { Circle().fill(Palette.muted.opacity(0.55)) }
        }
        .frame(width: 8, height: 8)
        .padding(1)
        .background(Palette.canvas, in: Circle())
    }

    private var qualityRange: ClosedRange<Double> {
        let values = solutions.map(\.quality)
        let low = min(0.9, (values.min() ?? 0.9) - 0.05)
        let high = max(1.2, (values.max() ?? 1.2) + 0.1)
        return low...high
    }

    private var powersOfTen: [Double] {
        let top = Double(max(20, (solutions.map(\.c).max() ?? 1) * 2))
        return Array(sequence(first: 1.0) { $0 * 10 <= top ? $0 * 10 : nil })
    }

    private func nearest(to location: CGPoint, _ proxy: ChartProxy, _ geometry: GeometryProxy) -> ScoredSolution? {
        guard let anchor = proxy.plotFrame else { return nil }
        let origin = geometry[anchor].origin
        var best: (solution: ScoredSolution, distance: CGFloat)?
        for solution in solutions {
            guard let x = proxy.position(forX: Double(solution.c)),
                  let y = proxy.position(forY: solution.quality) else { continue }
            let distance = hypot(x + origin.x - location.x, y + origin.y - location.y)
            if distance < best?.distance ?? 24 { best = (solution, distance) }
        }
        return best?.solution
    }
}

@MainActor
private final class QualityChartPointer: ObservableObject {
    @Published private(set) var hovered: ScoredSolution?

    func set(_ solution: ScoredSolution?) {
        if solution?.id != hovered?.id { hovered = solution }
    }
}

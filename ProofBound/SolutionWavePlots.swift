import SwiftUI

/// The wave’s height along a line, over two repeats.
struct WaveShapePlot: View {
    let shape: [Double]

    var body: some View {
        Canvas { context, size in
            let frame = CGRect(x: 6, y: 10, width: size.width - 12, height: size.height - 20)
            let limit: Double = max(shape.reduce(0) { max($0, abs($1)) }, .leastNormalMagnitude)
            func point(_ index: Int) -> CGPoint {
                CGPoint(x: frame.minX + CGFloat(index) / CGFloat(shape.count - 1) * frame.width,
                        y: frame.midY - CGFloat(shape[index] / limit) * frame.height / 2)
            }
            var guides = Path()
            guides.move(to: CGPoint(x: frame.minX, y: frame.midY))
            guides.addLine(to: CGPoint(x: frame.maxX, y: frame.midY))
            guides.move(to: CGPoint(x: frame.midX, y: frame.minY))
            guides.addLine(to: CGPoint(x: frame.midX, y: frame.maxY))
            context.stroke(guides, with: .color(Palette.line))
            var line = Path()
            line.addLines(shape.indices.map(point))
            context.stroke(line, with: .color(Palette.mark), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
        }
        .frame(height: 170)
        .accessibilityLabel("The wave, drawn over two repeats")
    }
}

/// The wave as a line, with its mirror image as rings.
struct WaveMirrorPlot: View {
    let mirror: [SolutionWave.MirrorPoint]
    let matches: Bool

    var body: some View {
        Canvas { context, size in
            let frame = CGRect(x: 10, y: 14, width: size.width - 20, height: size.height - 28)
            let values: [Double] = mirror.map(\.height) + mirror.map(\.reflected) + [0]
            let low: Double = values.min() ?? 0
            let high: Double = values.max() ?? 0
            let span: Double = high > low ? high - low : 1
            let range = SolutionWave.mirrorRange
            func point(_ position: Double, _ height: Double) -> CGPoint {
                CGPoint(x: frame.minX + CGFloat((position + range) / (2 * range)) * frame.width,
                        y: frame.maxY - CGFloat((height - low) / span) * frame.height)
            }
            var zero = Path()
            zero.move(to: point(-range, 0))
            zero.addLine(to: point(range, 0))
            context.stroke(zero, with: .color(Palette.line))
            var center = Path()
            center.move(to: CGPoint(x: frame.midX, y: frame.minY - 8))
            center.addLine(to: CGPoint(x: frame.midX, y: frame.maxY + 8))
            context.stroke(center, with: .color(Palette.muted), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            var line = Path()
            line.addLines(mirror.map { point($0.position, $0.height) })
            context.stroke(line, with: .color(Palette.mark), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            for (index, item) in mirror.enumerated() where index.isMultiple(of: 4) {
                let middle = point(item.position, item.reflected)
                context.stroke(Path(ellipseIn: CGRect(x: middle.x - 5, y: middle.y - 5, width: 10, height: 10)),
                               with: .color(matches ? Palette.ink : Palette.warning), lineWidth: 1.5)
            }
        }
        .frame(height: 170)
        .accessibilityLabel(matches ? "The wave and its mirror image, lying on top of each other"
                            : "The wave and its mirror image, which don’t line up")
    }
}

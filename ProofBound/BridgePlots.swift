import SwiftUI

struct CurvePointPlot: View {
    let prime: Int
    let points: [BridgePoint]
    var ringed: BridgePoint? = nil

    var body: some View {
        Canvas { context, size in
            let frame = CGRect(x: 26, y: 14, width: size.width - 40, height: size.height - 38)
            let p = prime
            let last = CGFloat(p - 1)
            let step = max(1, (p - 1) / 7)
            var guides = Path()
            for i in stride(from: 0, through: p - 1, by: step) {
                let offset = CGFloat(i) / last
                let x = frame.minX + offset * frame.width
                let y = frame.maxY - offset * frame.height
                guides.move(to: CGPoint(x: x, y: frame.minY))
                guides.addLine(to: CGPoint(x: x, y: frame.maxY))
                guides.move(to: CGPoint(x: frame.minX, y: y))
                guides.addLine(to: CGPoint(x: frame.maxX, y: y))
                if p <= 17 {
                    context.draw(Text(String(i)).font(.system(size: 9, design: .monospaced)).foregroundStyle(Palette.muted),
                                 at: CGPoint(x: x, y: frame.maxY + 13))
                    context.draw(Text(String(i)).font(.system(size: 9, design: .monospaced)).foregroundStyle(Palette.muted),
                                 at: CGPoint(x: frame.minX - 12, y: y))
                }
            }
            context.stroke(guides, with: .color(Palette.line))
            let diameter: CGFloat = p <= 17 ? 8 : p <= 97 ? 5 : 2.5
            for point in points {
                let x = frame.minX + CGFloat(point.x) / last * frame.width
                let y = frame.maxY - CGFloat(point.y) / last * frame.height
                let dot = Path(ellipseIn: CGRect(x: x - diameter / 2, y: y - diameter / 2,
                                                 width: diameter, height: diameter))
                context.fill(dot, with: .color(Palette.mark))
            }
            if let ringed {
                let x = frame.minX + CGFloat(ringed.x) / last * frame.width
                let y = frame.maxY - CGFloat(ringed.y) / last * frame.height
                context.stroke(Path(ellipseIn: CGRect(x: x - 8, y: y - 8, width: 16, height: 16)),
                               with: .color(Palette.warning), lineWidth: 2)
            }
        }
        .frame(height: 180)
        .accessibilityLabel("Plot of \(points.count) affine points modulo \(prime)")
    }
}

struct SpectrumPlot: View {
    let roots: [SpectrumPoint]
    let radius: Double

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let scale = min(size.width, size.height) * 0.35
            var axes = Path()
            axes.move(to: CGPoint(x: 13, y: center.y))
            axes.addLine(to: CGPoint(x: size.width - 13, y: center.y))
            axes.move(to: CGPoint(x: center.x, y: 13))
            axes.addLine(to: CGPoint(x: center.x, y: size.height - 13))
            context.stroke(axes, with: .color(Palette.line))
            let circle = Path(ellipseIn: CGRect(x: center.x - scale, y: center.y - scale,
                                                width: 2 * scale, height: 2 * scale))
            context.stroke(circle, with: .color(Palette.accent.opacity(0.55)),
                           style: StrokeStyle(lineWidth: 1, dash: [4, 5]))

            for (index, root) in roots.enumerated() {
                let x = center.x + CGFloat(root.real / radius) * scale
                let y = center.y - CGFloat(root.imaginary / radius) * scale
                let dot = Path(ellipseIn: CGRect(x: x - 4.5, y: y - 4.5, width: 9, height: 9))
                // The middle weight, αβ, is hollow so it stands apart from α² and β².
                context.fill(dot, with: .color(index == 1 && roots.count == 3 ? Palette.canvas : Palette.mark))
                context.stroke(dot, with: .color(Palette.mark), lineWidth: 1.5)
            }
            context.draw(Text("Re").font(.system(size: 10)).foregroundStyle(Palette.muted),
                         at: CGPoint(x: size.width - 16, y: center.y - 12))
            context.draw(Text("Im").font(.system(size: 10)).foregroundStyle(Palette.muted),
                         at: CGPoint(x: center.x + 16, y: 13))
        }
        .frame(height: 180)
        .accessibilityLabel("\(roots.count) \(roots.count == 1 ? "eigenvalue" : "eigenvalues") plotted in the complex plane, with multiplicity")
    }
}

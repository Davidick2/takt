import SwiftUI
import TaktCore

/// Початкове й кінцеве положення руху поруч.
struct Pose: View {
    let e: Exercise
    var body: some View {
        if let figure = e.figure {
            Canvas { context, size in
                let k = min(size.width / 212, size.height / 100)
                context.translateBy(x: (size.width - 212 * k) / 2, y: (size.height - 100 * k) / 2)
                context.scaleBy(x: k, y: k)
                draw(figure.gear + figure.start, in: context)
                var right = context
                right.translateBy(x: 112, y: 0)
                draw(figure.gear + figure.end, in: right)
            }
            .accessibilityElement()
            .accessibilityLabel("Схема руху, початок і кінець. " + e.name)
        } else {
            Image(systemName: "figure.strengthtraining.traditional").resizable().scaledToFit().foregroundStyle(Color.quiet)
                .accessibilityLabel(e.name)
        }
    }
    private func draw(_ strokes: [Figure.Stroke], in c: GraphicsContext) {
        for s in strokes {
            guard let first = s.points.first else { continue }
            switch s.kind {
            case .head, .weight:
                let box = CGRect(x: first.x - s.radius, y: first.y - s.radius, width: s.radius * 2, height: s.radius * 2)
                c.fill(Path(ellipseIn: box), with: .color(s.kind == .head ? .words : .record))
            default:
                var p = Path()
                p.addLines(s.points.map { CGPoint(x: $0.x, y: $0.y) })
                let look: (Color, CGFloat)
                switch s.kind {
                case .gear: look = (Color.quiet.opacity(0.55), 2.5)
                case .handle: look = (Color.quiet, 3)
                case .moving: look = (Color.accentInk, 7)
                default: look = (Color.words.opacity(0.8), 6)
                }
                c.stroke(p, with: .color(look.0), style: StrokeStyle(lineWidth: look.1, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

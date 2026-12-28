import SwiftUI
import TaktCore

/// Кольори схеми руху.
struct Look {
    var trunk = Color.words.opacity(0.8), head = Color.words
    var moving: Color
    var gear = Color.quiet.opacity(0.55), handle = Color.quiet, weight = Color.record
    /// Темна фігура на кольоровій картці.
    static let onFill = Look(trunk: .ink, head: .ink, moving: .white, gear: Color.ink.opacity(0.4), handle: Color.ink.opacity(0.7), weight: .ink)
    func draw(_ strokes: [Figure.Stroke], in c: GraphicsContext) {
        for s in strokes {
            guard let first = s.points.first else { continue }
            switch s.kind {
            case .head, .weight:
                let box = CGRect(x: first.x - s.radius, y: first.y - s.radius, width: s.radius * 2, height: s.radius * 2)
                c.fill(Path(ellipseIn: box), with: .color(s.kind == .head ? head : weight))
            default:
                var p = Path()
                p.addLines(s.points.map { CGPoint(x: $0.x, y: $0.y) })
                let line: (Color, CGFloat)
                switch s.kind {
                case .gear: line = (gear, 2.5)
                case .handle: line = (handle, 3)
                case .moving: line = (moving, 7)
                default: line = (trunk, 6)
                }
                c.stroke(p, with: .color(line.0), style: StrokeStyle(lineWidth: line.1, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
/// Схема вправи: один кадр для списків або початок і кінець поруч.
struct Pose: View {
    @Environment(\.hue) private var hue
    let e: Exercise
    var single = false
    var look: Look?
    var body: some View {
        let look = self.look ?? Look(moving: hue.text)
        if let figure = e.figure {
            Canvas { context, size in
                let width: CGFloat = single ? 100 : 212, k = min(size.width / width, size.height / 100)
                context.translateBy(x: (size.width - width * k) / 2, y: (size.height - 100 * k) / 2)
                context.scaleBy(x: k, y: k)
                look.draw(figure.gear + (single ? figure.end : figure.start), in: context)
                guard !single else { return }
                context.translateBy(x: 112, y: 0)
                look.draw(figure.gear + figure.end, in: context)
            }
            .accessibilityElement()
            .accessibilityLabel((single ? "Схема руху. " : "Схема руху, початок і кінець. ") + e.name)
        } else {
            Image(systemName: "figure.strengthtraining.traditional").resizable().scaledToFit().padding(single ? 8 : 0).foregroundStyle(look.moving)
                .accessibilityLabel(e.name)
        }
    }
}
/// Жива схема: чотири повторення, далі зупинка. Торкання запускає її знову.
struct Demo: View {
    @Environment(\.hue) private var hue
    @Environment(\.accessibilityReduceMotion) private var still
    let e: Exercise
    @State private var began: Date?
    private let beat = 2.6, reps = 4.0
    var body: some View {
        if let figure = e.figure, !still {
            Button { began = began == nil ? .now : nil } label: {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: began == nil)) { t in shape(figure, t.date) }
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: began == nil ? "play.fill" : "pause.fill").foregroundStyle(Color.words).frame(width: 44, height: 44).background(Color.raised, in: Circle())
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Показати рух. " + e.name)
            .onAppear { began = .now }
            .task(id: began) {
                guard began != nil else { return }
                try? await Task.sleep(for: .seconds(beat * reps))
                if !Task.isCancelled { began = nil }
            }
        } else {
            VStack(spacing: 6) {
                Pose(e: e)
                if e.figure != nil {
                    HStack { Text("Початок").frame(maxWidth: .infinity); Text("Кінець").frame(maxWidth: .infinity) }.font(.subheadline).foregroundStyle(Color.quiet)
                }
            }
        }
    }
    private func shape(_ figure: Figure, _ date: Date) -> some View {
        let time = began.map { max(0, date.timeIntervalSince($0)) } ?? 0
        let phase = (1 - cos(2 * Double.pi * time / beat)) / 2
        let strokes = figure.gear + figure.blend(phase), look = Look(moving: hue.text)
        return Canvas { c, size in
            let k = min(size.width, size.height) / 100
            c.translateBy(x: (size.width - 100 * k) / 2, y: (size.height - 100 * k) / 2)
            c.scaleBy(x: k, y: k)
            look.draw(strokes, in: c)
        }
    }
}

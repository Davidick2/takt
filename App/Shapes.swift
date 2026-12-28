import SwiftUI
import TaktCore

/// Фігура з групами м’язів, спереду або ззаду. Поле 84 × 202.
struct Anatomy: View {
    var groups: [String: Int]
    var back = false
    var on: Color
    var off: Color
    static let rear: Set<String> = ["Спина", "Трапеції", "Сідниці", "Задні дельти", "Трицепс", "Задня поверхня стегна", "Литки"]
    /// Чи більше задіяних м’язів видно ззаду.
    static func turned(_ groups: [String: Int]) -> Bool { groups.reduce(0) { $0 + (rear.contains($1.key) ? $1.value : -$1.value) } > 0 }
    /// Половина тіла: назва групи та координати x, y по черзі. Друга половина дзеркальна.
    struct Part {
        let name: String, points: [CGFloat]
        init(_ name: String, _ points: [CGFloat]) { self.name = name; self.points = points }
    }
    static func arms(_ shoulder: String, _ arm: String) -> [Part] {
        [Part(shoulder, [18, 35, 25, 37, 30, 45, 29, 52, 24, 49, 18, 41]), Part(arm, [25, 54, 30, 55, 33, 69, 30, 76, 26, 71]),
         Part("Передпліччя", [28, 79, 34, 74, 39, 95, 37, 101, 33, 98]), Part("", [36, 105, 40, 104, 41, 111, 38, 114])]
    }
    static let front: [Part] = [
        Part("Груди", [2.4, 39, 13, 37, 20, 43, 19, 52, 10, 57, 2.4, 55]), Part("Прес", [2.4, 60, 8, 61, 8, 69, 2.4, 69]),
        Part("Прес", [2.4, 73, 8, 73, 8, 81, 2.4, 81]), Part("Прес", [2.4, 85, 8, 85, 6, 97, 2.4, 100]),
        Part("Косі м’язи", [12, 61, 18, 57, 16, 74, 16, 89, 11, 93]), Part("", [10, 98, 17, 94, 18, 101, 7, 107]),
        Part("Квадрицепси", [8, 112, 18, 106, 22, 122, 19, 145, 12, 148, 9, 132]), Part("Привідні м’язи", [2.4, 110, 4.5, 114, 5.5, 132, 3, 126]),
        Part("", [11, 153, 18, 152, 18, 156, 12, 157]), Part("", [11, 162, 19, 161, 18, 178, 15, 190, 12, 190]), Part("", [11, 195, 16, 195, 19, 199, 11, 199])
    ] + arms("Плечі", "Біцепс")
    static let behind: [Part] = [
        Part("Трапеції", [2, 33, 14, 36, 9, 47, 2, 60]), Part("Спина", [6, 58, 13, 47, 21, 46, 18, 66, 12, 84, 2.4, 91, 2.4, 67]),
        Part("Сідниці", [2.4, 97, 13, 92, 20, 101, 18, 112, 8, 116, 2.4, 112]), Part("Задня поверхня стегна", [4, 121, 18, 117, 21, 128, 18, 146, 9, 148, 6, 134]),
        Part("Литки", [8, 153, 18, 152, 20, 165, 16, 180, 11, 180, 8, 166]), Part("", [11, 185, 16, 185, 17, 199, 10, 199])
    ] + arms("Задні дельти", "Трицепс")

    /// Готові контури обох половин. Об’єднання заливки з контуром округлює кути без подвійної прозорості.
    static func shapes(_ parts: [Part]) -> [(name: String, path: Path)] {
        parts.flatMap { part in
            [CGFloat(-1), 1].map { side in
                var p = Path()
                p.addLines(stride(from: 0, to: part.points.count, by: 2).map { CGPoint(x: side * part.points[$0], y: part.points[$0 + 1]) })
                p.closeSubpath()
                return (name: part.name, path: p.union(p.strokedPath(StrokeStyle(lineWidth: 2.2, lineJoin: .round))))
            }
        }
    }
    static let frontShapes = shapes(front), backShapes = shapes(behind)

    var body: some View {
        let top = Double(max(1, groups.values.max() ?? 1)), parts = back ? Self.backShapes : Self.frontShapes
        Canvas { c, s in
            let k = min(s.width / 84, s.height / 202)
            c.translateBy(x: s.width / 2, y: (s.height - 202 * k) / 2)
            c.scaleBy(x: k, y: k)
            c.fill(Path(ellipseIn: CGRect(x: -8.5, y: 2, width: 17, height: 22)), with: .color(off))
            for part in parts {
                let n = Double(groups[part.name] ?? 0)
                c.fill(part.path, with: .color(n == 0 || part.name.isEmpty ? off : on.opacity(0.45 + 0.55 * n / top)))
            }
        }
        .accessibilityHidden(true)
    }
}
/// Кінець грифа з дисками одного боку.
struct Barbell: View {
    let side: [Double]
    static func color(_ kg: Double) -> Color {
        switch kg {
        case 25...: return Color(red: 0.90, green: 0.28, blue: 0.30)
        case 20..<25: return Color(red: 0.24, green: 0.55, blue: 1)
        case 15..<20: return Color(red: 0.96, green: 0.74, blue: 0.38)
        case 10..<15: return Color(red: 0.27, green: 0.77, blue: 0.43)
        case 5..<10: return Color(red: 0.96, green: 0.97, blue: 0.98)
        case 2..<5: return Color(red: 0.90, green: 0.28, blue: 0.30)
        default: return Color(red: 0.65, green: 0.70, blue: 0.74)
        }
    }
    struct Disk { let kg: Double, width, height: CGFloat }
    var body: some View {
        let disks = side.map { Disk(kg: $0, width: $0 >= 10 ? 11 : 7, height: 32 + 58 * CGFloat(min(1, $0 / 20))) }
        let total = disks.reduce(CGFloat(60)) { $0 + $1.width + 2 }
        Canvas { c, s in
            let k = min(s.width / total, s.height / 92)
            c.translateBy(x: (s.width - total * k) / 2, y: s.height / 2)
            c.scaleBy(x: k, y: k)
            func bar(_ x: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path { Path(roundedRect: CGRect(x: x, y: -h / 2, width: w, height: h), cornerRadius: r) }
            c.fill(bar(0, 28, 7, 2), with: .color(Color.quiet.opacity(0.6)))
            c.fill(bar(31, total - 31, 10, 2), with: .color(Color.quiet.opacity(0.85)))
            c.fill(bar(26, 5, 22, 1.5), with: .color(Color.quiet))
            var x: CGFloat = 33
            for d in disks {
                let shape = bar(x, d.width, d.height, 3)
                c.fill(shape, with: .color(Self.color(d.kg)))
                c.stroke(shape, with: .color(Color.ink.opacity(0.35)), lineWidth: 0.8)
                x += d.width + 2
            }
        }
        .accessibilityHidden(true)
    }
    /// Останній набір варіантів зберігається, бо екран тренування перемальовується часто.
    @MainActor private static var cache: (key: String, ways: [Int: [Double]]) = ("", [:])
    /// Диски одного боку для точної ваги з наявних у калькуляторі.
    @MainActor static func side(_ kg: String, _ j: Journal) -> [Double]? {
        guard let target = number(kg), let bar = number(j.bar) else { return nil }
        let key = j.bar + j.stock.sorted { $0.key < $1.key }.map { "|\($0.key):\($0.value)" }.joined()
        if cache.key != key {
            var stock = [Double: Int]()
            for (k, v) in j.stock { if let n = number(k) { stock[n] = v } }
            cache = (key, plates(bar, stock: stock))
        }
        return cache.ways[Int((target * 1000).rounded())]
    }
}
/// Лінійка відпочинку: риски гаснуть справа наліво.
struct Ruler: View {
    let value: Double
    var color = Color.ink
    var body: some View {
        Canvas { c, s in
            let n = 36, step = s.width / CGFloat(n)
            for i in 0..<n {
                let h = s.height * (i % 6 == 0 ? 1 : 0.68)
                let r = CGRect(x: CGFloat(i) * step + step * 0.2, y: (s.height - h) / 2, width: step * 0.55, height: h)
                c.fill(Path(roundedRect: r, cornerRadius: 2), with: .color(color.opacity(Double(i) < value * Double(n) ? 1 : 0.2)))
            }
        }
        .accessibilityHidden(true)
    }
}
/// Півколо, поділене на частки.
struct Arc: View {
    struct Part { let share: Double, color: Color }
    let parts: [Part]
    var body: some View {
        Canvas { c, s in
            let line: CGFloat = 18, radius = min(s.width / 2, s.height) - line / 2, center = CGPoint(x: s.width / 2, y: s.height - line / 2)
            func arc(_ a: Double, _ b: Double, _ color: Color) {
                var p = Path()
                p.addArc(center: center, radius: radius, startAngle: .degrees(180 + 180 * a), endAngle: .degrees(180 + 180 * b), clockwise: false)
                c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: line))
            }
            arc(0, 1, .raised)
            var from = 0.0
            for p in parts where p.share > 0 { arc(from, max(from, from + p.share - 0.012), p.color); from += p.share }
        }
        .accessibilityHidden(true)
    }
}
/// Число з підписом.
struct Tile: View {
    let title, value: String
    var unit = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline).foregroundStyle(Color.quiet)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(value).digits(26)
                if !unit.isEmpty { Text(unit).font(.subheadline.weight(.semibold)).foregroundStyle(Color.quiet) }
            }.lineLimit(1).minimumScaleFactor(0.5)
        }
        .panel()
        .accessibilityElement(children: .combine)
    }
}

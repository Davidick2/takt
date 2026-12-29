import SwiftUI
import TaktCore

/// Колір, який можна затемнити або освітлити під час малювання.
struct Tone: Equatable {
    let r, g, b: Double
    init(_ v: UInt32) { r = Double(v >> 16 & 255) / 255; g = Double(v >> 8 & 255) / 255; b = Double(v & 255) / 255 }
    private init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    func shade(_ k: Double) -> Tone { k < 0 ? Tone(r * (1 + k), g * (1 + k), b * (1 + k)) : Tone(r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k) }
    var color: Color { Color(red: r, green: g, blue: b) }
}
/// Анатомічна фігура спереду або ззаду. Поле 724 × 1448.
struct Anatomy: View {
    /// Заливка групи м’язів: верхній і нижній колір переходу.
    typealias Paint = (String) -> (Color, Color)?
    let back: Bool
    let paint: Paint
    var rest = Color.muscle
    var skin = Color(red: 0.95, green: 0.95, blue: 0.98)
    var hair = Color(red: 0.55, green: 0.56, blue: 0.70)

    /// Працюють лише названі групи, яскравість залежить від кількості підходів.
    init(groups: [String: Int], back: Bool = false, on: Color = .strain, off: Color = .muscle, skin: Color? = nil) {
        let top = Double(max(1, groups.values.max() ?? 1))
        self.back = back
        paint = { name in
            guard let n = groups[name], n > 0 else { return nil }
            let color = on.opacity(0.5 + 0.5 * Double(n) / top)
            return (color, color)
        }
        rest = off
        if let skin { self.skin = skin; hair = skin }
    }
    /// Навантаження однієї вправи: основні м’язи червоні, допоміжні помаранчеві.
    init(work: [String: Int], back: Bool = false) {
        self.back = back
        paint = { name in
            guard let n = work[name], n > 0 else { return nil }
            return n > 1 ? (Tone(0xFF5A48).color, Tone(0xE0301C).color) : (Tone(0xFFB27A).color, Tone(0xF58A45).color)
        }
    }
    /// Кожна група має колір свого ступеня.
    init(tiers: [String: Tier], back: Bool = false) {
        self.back = back
        paint = { name in
            guard let t = tiers[name], t != .none else { return nil }
            let (a, b) = Badge.tones(t)
            return (a.color, b.color)
        }
    }
    static let rear: Set<String> = ["Спина", "Трапеції", "Сідниці", "Задні дельти", "Трицепс", "Задня поверхня стегна", "Литки"]
    /// Чи більше задіяних м’язів видно ззаду.
    static func turned(_ groups: [String: Int]) -> Bool { groups.reduce(0) { $0 + (rear.contains($1.key) ? $1.value : -$1.value) } > 0 }
    struct Shape { let name, group: String, path: Path }
    private static func shapes(_ back: Bool) -> [Shape] {
        Contour.all.filter { $0.back == back }.map { c in
            var p = Path()
            for s in c.steps {
                switch s {
                case let .move(x, y): p.move(to: CGPoint(x: x, y: y))
                case let .line(x, y): p.addLine(to: CGPoint(x: x, y: y))
                case let .curve(a, b, c, d, x, y): p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
                case .close: p.closeSubpath()
                }
            }
            return Shape(name: c.name, group: c.group, path: p)
        }
    }
    static let frontShapes = shapes(false), backShapes = shapes(true)
    /// Висота центра групи як частка зросту.
    static func center(_ group: String) -> CGFloat {
        let boxes = (rear.contains(group) ? backShapes : frontShapes).filter { $0.group == group }.map(\.path.boundingRect)
        guard let top = boxes.map(\.minY).min(), let bottom = boxes.map(\.maxY).max() else { return 0.3 }
        return (top + bottom) / 2 / 1448
    }
    var body: some View {
        Canvas { c, s in
            let k = min(s.width / 724, s.height / 1448)
            c.translateBy(x: (s.width - 724 * k) / 2, y: (s.height - 1448 * k) / 2)
            c.scaleBy(x: k, y: k)
            for shape in back ? Self.backShapes : Self.frontShapes {
                let plain = shape.name == "hair" ? hair : (["head", "hands", "feet", "ankles", "knees", "neck"].contains(shape.name) ? skin : rest)
                if let (a, b) = shape.group.isEmpty ? nil : paint(shape.group) {
                    c.fill(shape.path, with: .linearGradient(Gradient(colors: [a, b]), startPoint: CGPoint(x: 0, y: 180), endPoint: CGPoint(x: 0, y: 1250)))
                } else { c.fill(shape.path, with: .color(plain)) }
            }
        }
        .accessibilityHidden(true)
    }
}
/// Відзнака ступеня: щит із гранями, знаком Такту та крилами для вищих ступенів.
struct Badge: View {
    let tier: Tier
    /// Число замість знака Такту.
    var number = ""
    static func tones(_ t: Tier) -> (Tone, Tone) {
        switch t {
        case .none: return (Tone(0xC4C7DC), Tone(0x8E92B0))
        case .bronze: return (Tone(0xE8A978), Tone(0xA25A34))
        case .silver: return (Tone(0xE6ECF7), Tone(0x8D9CB8))
        case .gold: return (Tone(0xFFDC6B), Tone(0xD98F0E))
        case .emerald: return (Tone(0x58E6B4), Tone(0x0E8C69))
        case .diamond: return (Tone(0x7CC8FF), Tone(0x2A72E0))
        case .legend: return (Tone(0xD8A2FF), Tone(0x8432DC))
        }
    }
    /// Читабельний колір назви ступеня.
    static func text(_ t: Tier) -> Color {
        switch t {
        case .none, .silver: return .quiet
        case .bronze: return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.93, green: 0.66, blue: 0.47, alpha: 1) : UIColor(red: 0.53, green: 0.26, blue: 0.12, alpha: 1) })
        case .gold: return .record
        case .emerald: return Hue.green.text
        case .diamond: return .accentInk
        case .legend: return Hue.violet.text
        }
    }
    var body: some View {
        let (a, b) = Self.tones(tier)
        Canvas { c, s in
            let k = min(s.width / 124, s.height / 100)
            c.translateBy(x: s.width / 2, y: s.height / 2)
            c.scaleBy(x: k, y: k)
            func ray(_ i: Int, _ r: CGFloat) -> CGPoint { let g = -CGFloat.pi / 2 + CGFloat(i) * .pi / 3; return CGPoint(x: cos(g) * r, y: sin(g) * r) }
            func hexagon(_ r: CGFloat) -> Path { var p = Path(); p.addLines((0..<6).map { ray($0, r) }); p.closeSubpath(); return p }
            func ramp(_ x: Tone, _ y: Tone) -> GraphicsContext.Shading { .linearGradient(Gradient(colors: [x.color, y.color]), startPoint: CGPoint(x: 0, y: -45), endPoint: CGPoint(x: 0, y: 45)) }
            if tier >= .gold {
                for side in [CGFloat(-1), 1] {
                    for i in 0..<(tier >= .diamond ? 3 : 2) {
                        let y = CGFloat(-22 + i * 17), end = CGFloat(58 - i * 9)
                        var w = Path()
                        w.move(to: CGPoint(x: side * 26, y: y - 4))
                        w.addQuadCurve(to: CGPoint(x: side * end, y: y - 16), control: CGPoint(x: side * 44, y: y - 6))
                        w.addQuadCurve(to: CGPoint(x: side * 28, y: y + 16), control: CGPoint(x: side * (end - 2), y: y + 6))
                        w.closeSubpath()
                        c.fill(w, with: ramp(a.shade(0.2), b.shade(-0.2 * Double(i)))); c.stroke(w, with: .color(b.shade(-0.45).color), lineWidth: 1.5)
                    }
                }
            }
            let round = StrokeStyle(lineWidth: 7, lineJoin: .round), edge = GraphicsContext.Shading.color(b.shade(-0.45).color)
            c.stroke(hexagon(40), with: edge, style: round); c.fill(hexagon(40), with: edge)
            c.stroke(hexagon(38), with: ramp(a.shade(0.35), b), style: StrokeStyle(lineWidth: 3, lineJoin: .round)); c.fill(hexagon(38), with: ramp(a.shade(0.35), b))
            let light: [Color] = [.white.opacity(0.2), .black.opacity(0.08), .black.opacity(0.2), .black.opacity(0.28), .black.opacity(0.06), .white.opacity(0.32)]
            for i in 0..<6 {
                var p = Path()
                p.addLines([ray(i, 38), ray(i + 1, 38), ray(i + 1, 27), ray(i, 27)]); p.closeSubpath()
                c.fill(p, with: .color(light[i]))
            }
            c.fill(hexagon(26), with: ramp(b.shade(-0.1), b.shade(-0.42)))
            if number.isEmpty {
                var p = Path()
                for x in [CGFloat(-12), -3.5] { p.move(to: CGPoint(x: x, y: -11)); p.addLine(to: CGPoint(x: x, y: 11)) }
                p.addLines([CGPoint(x: 5, y: -11), CGPoint(x: 5, y: 11), CGPoint(x: 15, y: -2)])
                c.stroke(p, with: .color(.white), style: StrokeStyle(lineWidth: 5.2, lineCap: .round, lineJoin: .round))
            } else {
                c.draw(Text(number).font(.system(size: number.count > 2 ? 19 : 24, weight: .heavy)).foregroundColor(.white), at: .zero)
            }
        }
        .accessibilityHidden(true)
    }
}
/// Вогонь серії.
struct Flame: View {
    var lit = true
    private static let shape: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 4, y: -50))
        p.addCurve(to: CGPoint(x: 36, y: 14), control1: CGPoint(x: 10, y: -28), control2: CGPoint(x: 36, y: -16))
        p.addCurve(to: CGPoint(x: 0, y: 50), control1: CGPoint(x: 36, y: 36), control2: CGPoint(x: 20, y: 50))
        p.addCurve(to: CGPoint(x: -36, y: 14), control1: CGPoint(x: -20, y: 50), control2: CGPoint(x: -36, y: 36))
        p.addCurve(to: CGPoint(x: -20, y: -24), control1: CGPoint(x: -36, y: -2), control2: CGPoint(x: -26, y: -12))
        p.addCurve(to: CGPoint(x: -8, y: -10), control1: CGPoint(x: -16, y: -16), control2: CGPoint(x: -13, y: -12))
        p.addCurve(to: CGPoint(x: 4, y: -50), control1: CGPoint(x: -10, y: -26), control2: CGPoint(x: -6, y: -40))
        p.closeSubpath()
        return p
    }()
    var body: some View {
        Canvas { c, s in
            let k = min(s.width / 76, s.height / 102)
            c.translateBy(x: s.width / 2, y: s.height / 2)
            c.scaleBy(x: k, y: k)
            func layer(_ size: CGFloat, _ y: CGFloat) -> Path { Self.shape.applying(CGAffineTransform(translationX: 0, y: y).scaledBy(x: size, y: size)) }
            guard lit else { c.fill(layer(1, 0), with: .color(Color.quiet.opacity(0.45))); return }
            c.fill(layer(1, 0), with: .linearGradient(Gradient(colors: [Tone(0xFF5A36).color, Tone(0xFF9A1F).color]), startPoint: CGPoint(x: 0, y: -50), endPoint: CGPoint(x: 0, y: 50)))
            c.fill(layer(0.66, 16), with: .color(Tone(0xFFB52E).color))
            c.fill(layer(0.36, 31), with: .color(Tone(0xFFE27A).color))
        }
        .accessibilityHidden(true)
    }
}
/// Лінія значень із м’якою заливкою під нею.
struct Spark: View {
    let values: [Double]
    var body: some View {
        Canvas { c, s in
            guard values.count > 1 else { return }
            let top = max(1, values.max() ?? 1), step = (s.width - 14) / CGFloat(values.count - 1), height = s.height - 14
            let points = values.indices.map { CGPoint(x: 7 + CGFloat($0) * step, y: 7 + height * CGFloat(1 - values[$0] / top)) }
            var line = Path()
            line.addLines(points)
            var area = line
            area.addLine(to: CGPoint(x: 7 + CGFloat(values.count - 1) * step, y: s.height)); area.addLine(to: CGPoint(x: 7, y: s.height)); area.closeSubpath()
            c.fill(area, with: .linearGradient(Gradient(colors: [Color.brand.opacity(0.65), Color.brand.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
            c.stroke(line, with: .color(Color.accentInk), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            for p in points { c.fill(Path(ellipseIn: CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)), with: .color(Color.accentInk)) }
        }
        .accessibilityHidden(true)
    }
}
/// Смужка шляху до наступного рівня.
struct Track<S: ShapeStyle>: View {
    let value: Double
    let style: S
    var height: CGFloat = 8
    var back = Color.raised
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(back)
                if value > 0 { Capsule().fill(style).frame(width: max(height, g.size.width * min(1, value))) }
            }
        }.frame(height: height).accessibilityHidden(true)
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
    var color = Color.white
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

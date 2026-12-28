import SwiftUI
import TaktCore

private func hex(_ v: UInt32) -> UIColor {
    UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
}
private func dynamic(_ dark: UInt32, _ light: UInt32) -> Color {
    Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? hex(dark) : hex(light) })
}
extension Color {
    static let mintInk = Color(uiColor: hex(0x53E1C1))
    static let ink = Color(uiColor: hex(0x0C1013))
    static let base = dynamic(0x0C1013, 0xF3F6F7)
    static let panel = dynamic(0x171D22, 0xFFFFFF)
    static let raised = dynamic(0x232B32, 0xE6ECEE)
    static let words = dynamic(0xF4F7F9, 0x10181D)
    static let quiet = dynamic(0xA7B3BC, 0x4C5A63)
    static let accentInk = dynamic(0x53E1C1, 0x00614F)
    static let record = dynamic(0xF4BD60, 0x855300)
}

/// Колір тренувального дня: яскрава заливка під темний текст і читабельний відтінок для тексту.
struct Hue: Equatable {
    let fill, text: Color
    static let mint = Hue(fill: .mintInk, text: .accentInk)
    static let coral = Hue(fill: Color(uiColor: hex(0xFF8A6B)), text: dynamic(0xFF8A6B, 0x9E3417))
    static let blue = Hue(fill: Color(uiColor: hex(0x9DB1FF)), text: dynamic(0x9DB1FF, 0x3348AE))
    static let lime = Hue(fill: Color(uiColor: hex(0xC6E84F)), text: dynamic(0xC6E84F, 0x4A5E00))
    static let all = [mint, coral, blue, lime]
    static func of(_ p: Plan) -> Hue {
        if (1...7).contains(p.day) { return [lime, mint, blue, coral, lime, blue, coral][p.day - 1] }
        return all[p.title.unicodeScalars.reduce(0) { ($0 + Int($1.value)) % 4 }]
    }
}
private struct HueKey: EnvironmentKey { static let defaultValue = Hue.mint }
extension EnvironmentValues {
    var hue: Hue { get { self[HueKey.self] } set { self[HueKey.self] = newValue } }
}

struct MainButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.hue) private var hue
    /// Темна кнопка на кольоровій картці.
    var dark = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(enabled ? (dark ? Color.ink : hue.fill) : Color.raised, in: RoundedRectangle(cornerRadius: 16))
            .foregroundStyle(enabled ? (dark ? hue.fill : Color.ink) : Color.quiet)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
struct QuietButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var fill = true
    /// Для кольорової картки: темний напівпрозорий фон і темний текст.
    var soft = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 8)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: 44)
            .background(soft ? Color.ink.opacity(0.14) : Color.raised, in: RoundedRectangle(cornerRadius: 12))
            .foregroundStyle(soft ? Color.ink : (enabled ? Color.words : Color.quiet))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Знак Такту: три риски підходів, остання переходить у галочку. Заповнюється разом із прогресом.
struct Mark: View {
    var progress = 1.0
    var color = Color.accentInk
    var track = Color.quiet.opacity(0.35)
    var body: some View {
        Canvas { c, s in
            let top = s.height * 0.12, bottom = s.height * 0.88
            let style = StrokeStyle(lineWidth: max(2.5, s.width / 9), lineCap: .round, lineJoin: .round)
            for i in 0..<3 {
                let x = s.width * [0.12, 0.38, 0.64][i]
                var p = Path()
                p.move(to: CGPoint(x: x, y: top)); p.addLine(to: CGPoint(x: x, y: bottom))
                if i == 2 { p.addLine(to: CGPoint(x: s.width * 0.92, y: s.height * 0.42)) }
                c.stroke(p, with: .color(track), style: style)
                let part = min(1, max(0, progress * 3 - Double(i)))
                if part > 0 { c.stroke(p.trimmedPath(from: 0, to: part), with: .color(color), style: style) }
            }
        }
        .frame(width: 30, height: 26)
        .accessibilityHidden(true)
    }
}
/// Тонка смуга, поділена на вправи.
struct Segments: View {
    @Environment(\.hue) private var hue
    let parts: [Double]
    var current = -1
    var body: some View {
        HStack(spacing: 3) {
            ForEach(parts.indices, id: \.self) { i in
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(i == current ? Color.quiet.opacity(0.55) : Color.raised)
                        Capsule().fill(hue.text).frame(width: g.size.width * min(1, max(0, parts[i])))
                    }
                }
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Спільне тло списків для темної й світлої тем.
    func journal() -> some View {
        scrollContentBackground(.hidden).background(Color.base.ignoresSafeArea()).foregroundStyle(Color.words)
    }
    func card() -> some View { listRowBackground(Color.panel) }
    /// Велика поверхня поза списками.
    func panel(_ color: Color = .panel, radius: CGFloat = 20) -> some View {
        padding(16).frame(maxWidth: .infinity, alignment: .leading).background(color, in: RoundedRectangle(cornerRadius: radius))
    }
    /// Великі широкі цифри, які зростають разом із системним розміром тексту.
    func digits(_ size: CGFloat) -> some View { modifier(Digits(size)) }
    @MainActor func errors(_ s: Store) -> some View {
        alert("Такт", isPresented: Binding(get: { !s.errorText.isEmpty }, set: { if !$0 { s.errorText = "" } })) {
            Button("Добре") { s.errorText = "" }
        } message: { Text(s.errorText) }
    }
}
struct Digits: ViewModifier {
    @ScaledMetric private var size: CGFloat
    init(_ size: CGFloat) { _size = ScaledMetric(wrappedValue: size, relativeTo: .title) }
    func body(content: Content) -> some View { content.font(.system(size: size, weight: .heavy).width(.expanded).monospacedDigit()) }
}
/// Рядок, який за великого тексту переноситься вертикально.
struct Flow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    var spacing: CGFloat = 8
    @ViewBuilder var content: Content
    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing)) : AnyLayout(HStackLayout(spacing: spacing))
        layout { content }
    }
}

let weekdays = ["Будь-коли", "Понеділок", "Вівторок", "Середа", "Четвер", "П’ятниця", "Субота", "Неділя"]
let shortDays = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Нд"]
let calendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.firstWeekday = 2; c.locale = Locale(identifier: "uk_UA")
    return c
}()
func day(_ d: Date) -> String { label(d, "yyyy-MM-dd") }
func label(_ d: Date, _ format: String) -> String {
    let f = DateFormatter()
    f.calendar = calendar; f.locale = Locale(identifier: "uk_UA"); f.dateFormat = format
    return f.string(from: d)
}
func shifted(_ date: Date, _ n: Int) -> Date { calendar.date(byAdding: .day, value: n, to: date) ?? date }
func weekday(_ d: Date) -> Int { (calendar.component(.weekday, from: d) + 5) % 7 + 1 }
/// Ціле число з розділеними тисячами, наприклад «12 480».
func grouped(_ n: Double) -> String { n.rounded().formatted(.number.precision(.fractionLength(0)).locale(Locale(identifier: "uk_UA"))) }
func signed(_ n: Double) -> String { (n > 0 ? "+" : (n < 0 ? "−" : "±")) + ua(abs(n)) }
/// Українська форма слова після числа.
func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
    let a = abs(n) % 100, b = a % 10
    if a > 10 && a < 20 { return "\(n) " + many }
    if b == 1 { return "\(n) " + one }
    return "\(n) " + (b > 1 && b < 5 ? few : many)
}
func sets(_ n: Int) -> String { plural(n, "підхід", "підходи", "підходів") }
func duration(_ seconds: Int) -> String {
    let m = seconds / 60
    return m >= 60 ? "\(m / 60) год \(m % 60) хв" : "\(m) хв"
}

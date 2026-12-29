import SwiftUI
import TaktCore

private func hex(_ v: UInt32) -> UIColor {
    UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
}
private func dynamic(_ dark: UInt32, _ light: UInt32) -> Color {
    Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? hex(dark) : hex(light) })
}
extension Color {
    /// Заливка вибраного й головних кнопок, текст на ній темний.
    static let brand = Color(uiColor: hex(0x4FA8FF))
    static let ink = Color(uiColor: hex(0x0C0A17))
    static let base = dynamic(0x0C0A17, 0xF1EFF8)
    static let panel = dynamic(0x191628, 0xFFFFFF)
    static let raised = dynamic(0x2A2540, 0xE9E7F4)
    static let line = dynamic(0x332E4B, 0xDCD9EA)
    /// Тло під фігурою людини.
    static let stage = dynamic(0x332C59, 0xDAD5F5)
    static let words = dynamic(0xF6F5FC, 0x16132B)
    static let quiet = dynamic(0xA9A5C4, 0x57527A)
    static let accentInk = dynamic(0x6BBCFF, 0x1257B8)
    static let record = dynamic(0xFFC83D, 0x8A5600)
    static let done = dynamic(0x1E4326, 0xCFF0DA)
    static let tick = Color(uiColor: hex(0x3DD26C))
    static let gain = dynamic(0x3DD26C, 0x0B6B33)
    static let strain = Color(uiColor: hex(0xFF4D5E))
    /// Мускул, який у цій вправі чи занятті не працює.
    static let muscle = dynamic(0xB9BCD6, 0xB9BCD6)
}
extension LinearGradient {
    init(_ top: UInt32, _ bottom: UInt32, _ start: UnitPoint = .topLeading, _ end: UnitPoint = .bottomTrailing) {
        self.init(colors: [Color(uiColor: hex(top)), Color(uiColor: hex(bottom))], startPoint: start, endPoint: end)
    }
    static let fire = LinearGradient(0xC4480C, 0x8A2E06)
    static let sun = LinearGradient(0xFFD25A, 0xF59E0B, .top, .bottom)
    static let gold = LinearGradient(stops: [.init(color: Color(uiColor: hex(0xF9CF4A)), location: 0), .init(color: Color(uiColor: hex(0xD0901A)), location: 0.72), .init(color: Color(uiColor: hex(0xEFBE38)), location: 0.76), .init(color: Color(uiColor: hex(0xDB9F22)), location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let glow = LinearGradient(0x6FC0FF, 0x3E9BFF, .top, .bottom)
}

/// Колір тренувального дня: насичений перехід під білий текст і читабельний відтінок для тексту.
struct Hue: Equatable {
    let top, bottom: UInt32
    let text: Color
    var fill: Color { Color(uiColor: hex(top)) }
    var deep: Color { Color(uiColor: hex(bottom)) }
    var paint: LinearGradient { LinearGradient(top, bottom) }
    static let blue = Hue(top: 0x2F6FEA, bottom: 0x1A3A9E, text: dynamic(0x7CB8FF, 0x1D4FC4))
    static let red = Hue(top: 0xD42F4C, bottom: 0x7C1238, text: dynamic(0xFF8496, 0xB01E3E))
    static let green = Hue(top: 0x0B8157, bottom: 0x074A3C, text: dynamic(0x4FE0A2, 0x06623F))
    static let violet = Hue(top: 0x7A45EE, bottom: 0x43209C, text: dynamic(0xBC9BFF, 0x5B2BC4))
    static let all = [blue, red, green, violet]
    static func of(_ p: Plan) -> Hue {
        if (1...7).contains(p.day) { return [green, red, blue, violet, green, blue, red][p.day - 1] }
        return all[p.title.unicodeScalars.reduce(0) { ($0 + Int($1.value)) % 4 }]
    }
}
private struct HueKey: EnvironmentKey { static let defaultValue = Hue.blue }
extension EnvironmentValues {
    var hue: Hue { get { self[HueKey.self] } set { self[HueKey.self] = newValue } }
}

/// Об’ємна кнопка: нижній край темніший, під час натискання вона опускається.
struct MainButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.hue) private var hue
    /// Біла кнопка на кольоровій картці.
    var white = false
    var small = false
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: small ? 12 : 16), down: CGFloat = configuration.isPressed ? 3 : 0
        configuration.label
            .font(small ? .subheadline.weight(.heavy) : .headline.weight(.heavy))
            .multilineTextAlignment(.center)
            .padding(.horizontal, small ? 18 : 12)
            .frame(maxWidth: small ? nil : .infinity, minHeight: small ? 40 : 50)
            .foregroundStyle(enabled ? (white ? hue.deep : Color.ink) : Color.quiet)
            .background {
                if !enabled { shape.fill(Color.raised) }
                else if white { shape.fill(Color.white) }
                else { shape.fill(LinearGradient.glow) }
            }
            .offset(y: down)
            .background { shape.fill(!enabled ? Color.line : (white ? Color(white: 1, opacity: 0.45) : Color(red: 0.10, green: 0.36, blue: 0.74))).offset(y: 4) }
            .padding(.bottom, 4)
            .contentShape(Rectangle())
    }
}
struct QuietButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var fill = true
    /// Для кольорової картки: темний напівпрозорий фон і білий текст.
    var soft = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 8)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: 44)
            .background(soft ? Color.black.opacity(0.28) : Color.raised, in: RoundedRectangle(cornerRadius: 12))
            .overlay { if !soft { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.line, lineWidth: 1) } }
            .foregroundStyle(soft ? Color.white : (enabled ? Color.words : Color.quiet))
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
    func panel(radius: CGFloat = 20) -> some View {
        padding(16).frame(maxWidth: .infinity, alignment: .leading).plate(Color.panel, radius: radius)
    }
    /// Кольорова картка з м’яким світлом у верхньому куті.
    func hero<S: ShapeStyle>(_ style: S, radius: CGFloat = 26) -> some View {
        padding(16).frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(.white)
            .background {
                ZStack(alignment: .topTrailing) {
                    Rectangle().fill(style)
                    RadialGradient(colors: [.white.opacity(0.28), .clear], center: .center, startRadius: 0, endRadius: 150).frame(width: 300, height: 300).offset(x: 70, y: -60)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius))
    }
    /// Заливка з тонкою рамкою.
    func plate<S: ShapeStyle>(_ style: S, radius: CGFloat = 16) -> some View {
        background(style, in: RoundedRectangle(cornerRadius: radius)).overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Color.line, lineWidth: 1))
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

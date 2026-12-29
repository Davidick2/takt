import SwiftUI
import TaktCore

private func hex(_ v: UInt32) -> UIColor {
    UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
}
private func dynamic(_ dark: UInt32, _ light: UInt32) -> Color {
    Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? hex(dark) : hex(light) })
}
extension Color {
    /// Акцент малюнків і графіків.
    static let brand = Color(uiColor: hex(0x33A6FF))
    /// Заливка головної кнопки під білий текст.
    static let action = Color(uiColor: hex(0x0F76D4))
    static let ink = Color(uiColor: hex(0x14181C))
    static let base = dynamic(0x2A2F35, 0xF6F7F9)
    static let panel = dynamic(0x30363D, 0xFFFFFF)
    /// Темні поля й кнопки, утоплені в тло.
    static let raised = dynamic(0x1E2227, 0xE6E9EE)
    static let line = dynamic(0x565D65, 0xC6CCD4)
    /// М’яка синя заливка малих кнопок.
    static let soft = dynamic(0x2B4A63, 0xDCEBF8)
    static let softInk = dynamic(0x7CC7FF, 0x0B5FAE)
    /// Тло під схемою тіла.
    static let stage = dynamic(0x353C44, 0xE9EDF1)
    static let words = dynamic(0xFFFFFF, 0x1B1F24)
    static let quiet = dynamic(0xA3A9B0, 0x565D66)
    static let accentInk = dynamic(0x4DB1FF, 0x0B5FAE)
    static let record = dynamic(0xFFC83D, 0x8A5600)
    static let done = dynamic(0x1F4A33, 0xCFF0DA)
    static let tick = Color(uiColor: hex(0x34C759))
    static let gain = dynamic(0x4CD964, 0x0B6B33)
    static let strain = Color(uiColor: hex(0xFF4D3D))
    /// Точки й лінії графіків.
    static let plot = dynamic(0xA97BFF, 0x7A3FF2)
    /// М’яз, який у цій вправі чи занятті не працює.
    static let muscle = dynamic(0x9BA3AC, 0xB4BBC3)
    /// Обличчя, руки та стопи на схемі м’язів і волосся, помітне на обох фонах.
    static let skin = dynamic(0xE9ECEF, 0xD3D8DE)
    static let hair = dynamic(0x6B737C, 0x5B636C)
}
/// Непрозорі панелі вгорі й унизу, спільні для всіх вкладок.
@MainActor func chrome() {
    let bar = UITabBarAppearance()
    bar.configureWithOpaqueBackground()
    bar.backgroundColor = UIColor(Color.base); bar.shadowColor = UIColor(Color.line)
    for look in [bar.stackedLayoutAppearance, bar.inlineLayoutAppearance, bar.compactInlineLayoutAppearance] {
        look.normal.iconColor = UIColor(Color.quiet); look.normal.titleTextAttributes = [.foregroundColor: UIColor(Color.quiet)]
        look.selected.iconColor = UIColor(Color.words); look.selected.titleTextAttributes = [.foregroundColor: UIColor(Color.words)]
    }
    UITabBar.appearance().standardAppearance = bar; UITabBar.appearance().scrollEdgeAppearance = bar
    let top = UINavigationBarAppearance()
    top.configureWithOpaqueBackground()
    top.backgroundColor = UIColor(Color.base); top.shadowColor = .clear
    top.titleTextAttributes = [.foregroundColor: UIColor(Color.words)]; top.largeTitleTextAttributes = [.foregroundColor: UIColor(Color.words)]
    UINavigationBar.appearance().standardAppearance = top; UINavigationBar.appearance().scrollEdgeAppearance = top; UINavigationBar.appearance().compactAppearance = top
}

/// Одна головна дія екрана: суцільна синя кнопка.
struct MainButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).multilineTextAlignment(.center)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(enabled ? Color.white : Color.quiet)
            .background(enabled ? Color.action : Color.raised, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
/// Другорядна дія: темна кнопка з білим текстом.
struct QuietButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var fill = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 10)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: 44)
            .background(Color.raised, in: RoundedRectangle(cornerRadius: 10))
            .foregroundStyle(enabled ? Color.words : Color.quiet)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
/// Вигляд малої синьої кнопки. Зона дотику лишається 44 пункти.
struct Chip: ViewModifier {
    func body(content: Content) -> some View {
        content.font(.subheadline.weight(.semibold)).lineLimit(1).foregroundStyle(Color.softInk)
            .padding(.horizontal, 11).frame(minWidth: 44, minHeight: 34)
            .background(Color.soft, in: RoundedRectangle(cornerRadius: 10))
            .frame(minHeight: 44).contentShape(Rectangle())
    }
}
struct ChipButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.modifier(Chip()).opacity(configuration.isPressed ? 0.6 : 1) }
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
    let parts: [Double]
    var current = -1
    var body: some View {
        HStack(spacing: 3) {
            ForEach(parts.indices, id: \.self) { i in
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(i == current ? Color.quiet.opacity(0.55) : Color.raised)
                        Capsule().fill(Color.brand).frame(width: g.size.width * min(1, max(0, parts[i])))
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
    /// Картка без заливки з тонкою рамкою.
    func outline(_ inset: CGFloat = 16) -> some View {
        padding(inset).frame(maxWidth: .infinity, alignment: .leading).contentShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.line, lineWidth: 1))
    }
    /// Рядок списку просто на тлі екрана.
    func plainRow() -> some View { listRowBackground(Color.base).listRowSeparator(.hidden) }
    func chip() -> some View { modifier(Chip()) }
    /// Великі рівні цифри, які зростають разом із системним розміром тексту.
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
    func body(content: Content) -> some View { content.font(.system(size: size, weight: .bold).monospacedDigit()) }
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
/// Скільки днів минуло, наприклад «7 днів тому».
func ago(_ d: Date) -> String {
    let n = calendar.dateComponents([.day], from: calendar.startOfDay(for: d), to: calendar.startOfDay(for: .now)).day ?? 0
    return n <= 0 ? "сьогодні" : (n == 1 ? "вчора" : plural(n, "день", "дні", "днів") + " тому")
}
/// Підхід для списків: «70 кг × 8».
func best(_ r: Row, _ m: Mode) -> String {
    let text = r.result(m)
    guard [Mode.load, .pair, .extra].contains(m), let cut = text.range(of: " × ") else { return m == .body ? text + " повт." : text }
    return text[..<cut.lowerBound] + " кг" + text[cut.lowerBound...]
}

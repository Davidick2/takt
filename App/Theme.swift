import SwiftUI
import TaktCore

private func hex(_ v: UInt32) -> UIColor {
    UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
}
private func dynamic(_ dark: UInt32, _ light: UInt32) -> Color {
    Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? hex(dark) : hex(light) })
}
extension Color {
    /// Тепло працюючого м’яза: головна дія, відпочинок і вибрані елементи.
    static let brand = Color(uiColor: hex(0xFF7F4D))
    /// Заливка головної кнопки під темний текст.
    static let action = brand
    static let ink = Color(uiColor: hex(0x14161C))
    static let base = dynamic(0x0E1015, 0xF2F3F7)
    static let panel = dynamic(0x1A1D25, 0xFFFFFF)
    /// Поля й кнопки на панелі.
    static let raised = dynamic(0x2A2E39, 0xE8EAF0)
    static let line = dynamic(0x323744, 0xD6D9E1)

    /// Тло під фігурами.
    static let stage = dynamic(0x242833, 0xE9EBF1)
    static let words = dynamic(0xFFFFFF, 0x171A21)
    static let quiet = dynamic(0xA9AFBC, 0x565C68)
    static let accentInk = dynamic(0xFF9D75, 0xA8380B)
    static let record = dynamic(0xFFC83D, 0x8A5600)
    static let done = dynamic(0x143F2D, 0xCDF3DC)
    static let tick = Color(uiColor: hex(0x35D483))
    static let gain = dynamic(0x4ADE8F, 0x0A6B3B)
    static let strain = Color(uiColor: hex(0xFF4D3D))
    /// Точки, лінії та стовпчики графіків.
    static let plot = dynamic(0x7FA6FF, 0x2B55DF)
    /// М’яз, який у цій вправі чи занятті не працює.
    static let muscle = dynamic(0x858D9B, 0xB4BBC6)
    /// Обличчя, руки та стопи на схемі м’язів і волосся, помітне на обох фонах.
    static let skin = dynamic(0xE9ECEF, 0xD3D8DE)
    static let hair = dynamic(0x5C6472, 0x5B636C)
}
/// Колір тренувального дня. Ним залито картку, тренування й дату в календарі.
struct Hue: Equatable {
    let tone: Tone
    /// Від понеділка до неділі. На кожному читається білий текст.
    static let all = [0x7A35B8, 0x2B55DF, 0x0A6C8C, 0xB3236B, 0x7A5A12, 0x0B7355, 0x4A45C0].map { Hue(tone: Tone($0)) }
    /// День без дати отримує сталий колір за назвою.
    static func of(_ p: Plan) -> Hue {
        let n = p.day > 0 ? p.day - 1 : p.title.unicodeScalars.reduce(0) { ($0 + Int($1.value)) % 7 }
        return all[n % 7]
    }
    var color: Color { tone.color }
    var fill: LinearGradient { LinearGradient(colors: [tone.color, tone.shade(-0.34).color], startPoint: .topLeading, endPoint: .bottomTrailing) }
    /// Відтінок для крапок і рамок на тлі екрана.
    var mark: Color {
        let light = UIColor(tone.color), dark = UIColor(tone.shade(0.4).color)
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}
/// Панелі вгорі й унизу, спільні для всіх вкладок.
@MainActor func chrome() {
    let bar = UITabBarAppearance()
    bar.configureWithOpaqueBackground()
    bar.backgroundColor = UIColor(Color.base); bar.shadowColor = .clear
    for look in [bar.stackedLayoutAppearance, bar.inlineLayoutAppearance, bar.compactInlineLayoutAppearance] {
        look.normal.iconColor = UIColor(Color.quiet); look.normal.titleTextAttributes = [.foregroundColor: UIColor(Color.quiet)]
        look.selected.iconColor = UIColor(Color.accentInk); look.selected.titleTextAttributes = [.foregroundColor: UIColor(Color.accentInk)]
    }
    UITabBar.appearance().standardAppearance = bar; UITabBar.appearance().scrollEdgeAppearance = bar
    let top = UINavigationBarAppearance()
    top.configureWithOpaqueBackground()
    top.backgroundColor = UIColor(Color.base); top.shadowColor = .clear
    let large = UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: .systemFont(ofSize: 40, weight: .heavy, width: .condensed), maximumPointSize: 58)
    top.titleTextAttributes = [.foregroundColor: UIColor(Color.words)]; top.largeTitleTextAttributes = [.foregroundColor: UIColor(Color.words), .font: large]
    UINavigationBar.appearance().standardAppearance = top; UINavigationBar.appearance().scrollEdgeAppearance = top; UINavigationBar.appearance().compactAppearance = top
}

/// Одна головна дія екрана.
struct MainButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var fill = Color.action
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold)).multilineTextAlignment(.center)
            .padding(.horizontal, 14).padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(enabled ? Color.ink : Color.quiet)
            .background(enabled ? fill : Color.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.98 : 1).opacity(configuration.isPressed ? 0.8 : 1)
    }
}
/// Другорядна дія.
struct QuietButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var fill = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: 46)
            .background(Color.raised, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .foregroundStyle(enabled ? Color.words : Color.quiet)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
/// Кнопка на кольоровій картці. Бере колір тексту картки.
struct GlassButton: ButtonStyle {
    var tint = Color.white
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold)).foregroundStyle(tint)
            .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 46)
            .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
/// Вигляд малої кнопки. Зона дотику лишається 44 пункти.
struct Chip: ViewModifier {
    func body(content: Content) -> some View {
        content.font(.subheadline.weight(.semibold)).lineLimit(1).foregroundStyle(Color.words)
            .padding(.horizontal, 12).frame(minWidth: 36, minHeight: 36)
            .background(Color.raised, in: Capsule())
            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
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

extension View {
    /// Спільне тло списків для темної й світлої тем.
    func journal() -> some View {
        scrollContentBackground(.hidden).background(Color.base.ignoresSafeArea()).foregroundStyle(Color.words)
    }
    func card() -> some View { listRowBackground(Color.panel) }
    /// Картка на тлі екрана.
    func slab(_ inset: CGFloat = 18) -> some View {
        padding(inset).frame(maxWidth: .infinity, alignment: .leading).contentShape(RoundedRectangle(cornerRadius: 24))
            .background(Color.panel, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
    /// Картка, залита кольором дня.
    func flood(_ hue: Hue, _ inset: CGFloat = 18) -> some View {
        padding(inset).frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(Color.white).contentShape(RoundedRectangle(cornerRadius: 28))
            .background(hue.fill, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
    /// М’яке світло під фігурою на кольоровій картці.
    func lit() -> some View {
        background { EllipticalGradient(colors: [.white.opacity(0.42), .white.opacity(0.16), .white.opacity(0)], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5).scaleEffect(1.2) }
    }
    /// Рядок списку просто на тлі екрана.
    func plainRow() -> some View { listRowBackground(Color.base).listRowSeparator(.hidden) }
    func chip() -> some View { modifier(Chip()) }
    /// Великі рівні цифри, які зростають разом із системним розміром тексту.
    func digits(_ size: CGFloat) -> some View { modifier(Digits(size, .compressed)) }
    /// Заголовок вузьким жирним шрифтом, щоб довгі українські слова лишалися великими.
    func poster(_ size: CGFloat) -> some View { modifier(Digits(size, .condensed)) }
    @MainActor func errors(_ s: Store) -> some View {
        alert("Такт", isPresented: Binding(get: { !s.errorText.isEmpty }, set: { if !$0 { s.errorText = "" } })) {
            Button("Добре") { s.errorText = "" }
        } message: { Text(s.errorText) }
    }
}
struct Digits: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let width: Font.Width
    init(_ size: CGFloat, _ width: Font.Width) { _size = ScaledMetric(wrappedValue: size, relativeTo: .title); self.width = width }
    func body(content: Content) -> some View { content.font(.system(size: size, weight: .heavy).width(width).monospacedDigit()) }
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
/// Плитки рівними рядами. У рядку List замість LazyVGrid: та сітка підвішувала екран на iPhone 17.
struct Tiles<Item, Cell: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    let items: [Item]
    let columns: Int
    var gap: CGFloat = 12
    @ViewBuilder let cell: (Item) -> Cell
    var body: some View {
        let n = size.isAccessibilitySize ? 1 : columns
        VStack(spacing: gap) {
            ForEach(Array(stride(from: 0, to: items.count, by: n)), id: \.self) { i in
                HStack(alignment: .top, spacing: gap) {
                    ForEach(Array(i..<(i + n)), id: \.self) { j in
                        if j < items.count { cell(items[j]).frame(maxWidth: .infinity) }
                        else { Color.clear.frame(maxWidth: .infinity).frame(height: 0).accessibilityHidden(true) }
                    }
                }
            }
        }
    }
}
/// Нерозривні пропуски, щоб число не відривалося від свого слова.
func solid(_ s: String) -> String { s.replacingOccurrences(of: " ", with: "\u{00A0}") }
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

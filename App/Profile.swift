import SwiftUI
import TaktCore
import Charts
import UniformTypeIdentifiers
import UserNotifications

struct Profile: View {
    @EnvironmentObject var s: Store
    @Environment(\.dynamicTypeSize) private var size
    var streak: Int { s.db.streak(now: .now, calendar: calendar) }
    /// Кількість занять, після яких з’являється відзнака за регулярність.
    static let medals = [10, 25, 50, 100, 200, 300, 500]
    static let ranks: [Tier] = [.bronze, .silver, .gold, .emerald, .diamond, .legend, .legend]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                person
                if !s.db.conflicts.isEmpty { NavigationLink { Conflicts() } label: { go("Звірити зміни з годинника", "exclamationmark.arrow.triangle.2.circlepath").slab() }.buttonStyle(.plain) }
                Dashboard()
                NavigationLink { Muscles() } label: { muscles }.buttonStyle(.plain)
                regularity
                VStack(alignment: .leading, spacing: 0) {
                    Text("Зал та інструменти").poster(22).padding(.bottom, 6).accessibilityAddTraits(.isHeader)
                    NavigationLink { Plates() } label: { go("Калькулятор дисків", "circle.circle") }
                    Divider().overlay(Color.line)
                    NavigationLink { Gym() } label: { go("Обладнання Basic-Fit", "dumbbell") }
                    Divider().overlay(Color.line)
                    NavigationLink { Builder() } label: { go("Конструктор програм", "wand.and.stars") }
                    if s.db.nutrition {
                        Divider().overlay(Color.line)
                        NavigationLink { Nutrition() } label: { go("Харчування", "fork.knife") }
                    }
                }.buttonStyle(.plain).slab()
            }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 28)
        }
        .background(Color.base.ignoresSafeArea()).foregroundStyle(Color.words)
        .navigationTitle("Профіль").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarLeading) {
                NavigationLink { Preferences() } label: { Image(systemName: "gearshape.fill") }.accessibilityLabel("Налаштування")
                NavigationLink { Measures() } label: { Image(systemName: "ruler.fill") }.accessibilityLabel("Виміри")
            }
        }
    }
    func go(_ name: String, _ icon: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).foregroundStyle(Color.words).frame(width: 40, height: 40).background(Color.raised, in: Circle())
            Text(name).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentInk)
        }.frame(minHeight: 56).contentShape(Rectangle())
    }
    /// Відзнака рівня замість фото, ім’я та шлях до наступного рівня.
    var person: some View {
        let n = s.db.history.count, l = Level(n), tier = Tier(level: l.number), (a, b) = Badge.tones(tier)
        return VStack(alignment: .leading, spacing: 14) {
            Flow(spacing: 14) {
                Badge(tier: tier).frame(width: 136, height: 112).padding(.leading, -8)
                VStack(alignment: .leading, spacing: 0) {
                    TextField("Ім’я", text: $s.db.name, prompt: Text("Ім’я").foregroundStyle(Color.quiet)).font(.title3.bold()).frame(minHeight: 34)
                    Text("Рівень \(l.number)").poster(38).lineLimit(1).minimumScaleFactor(0.6)
                    Text("Тренувань: \(n)").foregroundStyle(Color.quiet).monospacedDigit()
                }
            }
            Track(value: Double(n - l.from) / Double(l.to - l.from), style: LinearGradient(colors: [a.color, b.color], startPoint: .leading, endPoint: .trailing), height: 14)
            Text("До рівня \(l.number + 1) ще " + plural(l.to - n, "тренування", "тренування", "тренувань")).font(.subheadline.weight(.medium)).foregroundStyle(Color.quiet).monospacedDigit()
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color.panel)
                .overlay(RadialGradient(colors: [a.color.opacity(0.42), a.color.opacity(0)], center: .init(x: 0.2, y: 0.3), startRadius: 0, endRadius: 210).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous)))
        }
    }
    var muscles: some View {
        let tiers = s.db.muscleSets.mapValues { Tier(sets: $0) }, best = tiers.values.max() ?? Tier.none
        return HStack(spacing: 14) {
            HStack(spacing: 2) { Anatomy(tiers: tiers).frame(width: 78, height: 156); Anatomy(tiers: tiers, back: true).frame(width: 78, height: 156) }
            VStack(alignment: .leading, spacing: 4) {
                Text("Мої м’язи").poster(24)
                Text(best == Tier.none ? "Кожна група отримає ступінь після першого підходу." : "Найвищий ступінь: " + best.title.lowercased()).font(.subheadline).foregroundStyle(Color.quiet)
            }.multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentInk)
        }.slab().accessibilityElement(children: .combine)
    }
    var regularity: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Регулярність").poster(24).accessibilityAddTraits(.isHeader)
            Stepper(s.db.goal == 0 ? "Ціль на тиждень не задана" : "Ціль на тиждень " + plural(s.db.goal, "день", "дні", "днів"), value: $s.db.goal, in: 0...7)
            if s.db.goal > 0 { Label(streak > 0 ? "Серія " + plural(streak, "тиждень", "тижні", "тижнів") : "Серія почнеться після першого виконаного тижня", systemImage: "flame.fill").monospacedDigit() }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) { ForEach(Array(zip(Self.medals, Self.ranks)), id: \.0) { m, tier in medal(m, tier) } }
            }
            Text("Рівень і відзнаки ростуть лише від кількості тренувань. Вага на них не впливає, дні відпочинку нічого не скасовують.").font(.footnote).foregroundStyle(Color.quiet)
        }.slab()
    }
    func medal(_ m: Int, _ tier: Tier) -> some View {
        let on = m <= s.db.history.count, text = on ? "отримано" : "ще \(m - s.db.history.count)"
        return VStack(spacing: 4) {
            Badge(tier: on ? tier : Tier.none, number: "\(m)").frame(width: 84, height: 68).opacity(on ? 1 : 0.45)
            Text(text).font(.caption).foregroundStyle(Color.quiet)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .ignore).accessibilityLabel("Відзнака за \(m) тренувань, " + text)
    }
}
/// Налаштування, підключення й власні дані.
struct Preferences: View {
    @EnvironmentObject var s: Store
    @EnvironmentObject var music: Spotify
    @State private var export = false
    @State private var json = true
    @State private var doc = Backup()
    @State private var undo: UUID?
    var body: some View {
        List {
            settings
            connections
            Section {
                Button("Додати мої 3 дні") { s.setup = true }
                Button("Імпортувати Strong або відновити копію") { s.importFile = true }
                Button("Експорт журналу в CSV") { save(false) }
                Button("Повна копія в JSON") { save(true) }
                ForEach(imports, id: \.id) { x in Button("Відкотити імпорт: \(x.count) занять, \(x.range)") { undo = x.id } }
            } header: { Text("Мої дані") } footer: { Text("Усе зберігається лише на цьому iPhone. Зробіть JSON-копію перед видаленням або перевстановленням застосунку.") }.card()
            Section { NavigationLink("Використані матеріали") { Credits() } }.card()
        }
        .journal()
        .navigationTitle("Налаштування").navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $export, document: doc, contentType: json ? .json : .commaSeparatedText, defaultFilename: "Takt-" + day(.now)) { result in
            if case .failure(let e) = result { s.errorText = e.localizedDescription }
        }
        .confirmationDialog("Видалити заняття цього імпорту?", isPresented: Binding(get: { undo != nil }, set: { if !$0 { undo = nil } }), titleVisibility: .visible, presenting: undo) { id in
            Button("Відкотити імпорт", role: .destructive) { s.db.history.removeAll { $0.batch == id } }
        }
    }
    var imports: [(id: UUID, count: Int, range: String)] {
        Dictionary(grouping: s.db.history.filter { $0.batch != nil }) { $0.batch! }.map { id, list in
            let sorted = list.sorted { $0.start < $1.start }
            return (id: id, count: list.count, range: (sorted.first?.stamp("dd.MM.yy") ?? "") + "–" + (sorted.last?.stamp("dd.MM.yy") ?? ""))
        }.sorted { $0.range < $1.range }
    }
    var settings: some View {
        Section("Налаштування") {
            Picker("Тема", selection: $s.db.theme) { Text("Темна").tag(1); Text("Світла").tag(2); Text("Системна").tag(0) }
            Toggle("Підказки прогресії", isOn: $s.db.tips)
            Picker("Сигнал після відпочинку", selection: $s.db.signal) { Text("Вібрація").tag(0); Text("Звук").tag(1); Text("Тиша").tag(2) }
            Toggle("Сповіщення на заблокованому екрані", isOn: Binding(get: { s.db.alerts }, set: { on in
                guard on else { s.db.alerts = false; return }
                Task {
                    let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) == true
                    s.db.alerts = ok
                    if !ok { s.errorText = "Дозвольте сповіщення для Такту в параметрах iPhone." }
                }
            }))
            Toggle("Розділ «Харчування»", isOn: $s.db.nutrition)
        }.card()
    }
    var connections: some View {
        Section("Підключення") {
            Button { s.tab = 3 } label: { LabeledContent("Spotify", value: music.connected ? "Під’єднано" : "Не під’єднано").foregroundStyle(Color.words) }
            Toggle("Запис у «Здоров’я»", isOn: Binding(get: { s.db.health }, set: { on in if on { Task { await s.enableHealth() } } else { s.db.health = false } }))
            LabeledContent("Apple Watch", value: s.sync)
        }.card()
    }
    func save(_ full: Bool) {
        do {
            json = full
            if full { doc.data = try Archive.export(s.db); _ = try Archive.decode(doc.data) }
            else { doc.data = Data(("\u{feff}" + s.db.csv()).utf8) }
            export = true
        } catch { s.errorText = error.localizedDescription }
    }
}
/// Дві версії одного заняття: з годинника та з телефона.
struct Conflicts: View {
    @EnvironmentObject var s: Store
    var body: some View {
        List {
            Section {
                if s.db.conflicts.isEmpty { Text("Розбіжностей немає.").foregroundStyle(Color.quiet) }
                ForEach(s.db.conflicts, id: \.revision) { a in
                    DisclosureGroup(a.plan.title + " · " + a.stamp("d MMMM HH:mm")) {
                        ForEach(a.plan.blocks) { b in
                            Text(b.ex.name + ": " + b.rows.map { $0.result(b.ex.mode) + ($0.done ? " ✓" : "") }.joined(separator: ", ")).font(.subheadline)
                        }
                        if s.db.history.contains(where: { $0.id == a.id }) { Button("Узяти цю версію замість збереженої") { take(a) } }
                        Button("Залишити поточну версію", role: .destructive) { s.db.conflicts.removeAll { $0.revision == a.revision } }
                    }
                }
            } footer: { Text("Обидві версії збережено. Підходи не подвоюються.") }.card()
        }.journal().navigationTitle("Зміни з годинника").navigationBarTitleDisplayMode(.inline)
    }
    func take(_ a: Session) {
        guard let i = s.db.history.firstIndex(where: { $0.id == a.id }) else { return }
        do {
            var j = s.db
            var x = try a.finished(a.end ?? j.history[i].end ?? .now)
            x.end = j.history[i].end
            j.history[i] = x; j.conflicts.removeAll { $0.revision == a.revision }
            s.db = j
        } catch { s.errorText = error.localizedDescription }
    }
}
/// Ступені всіх груп м’язів.
struct Muscles: View {
    @EnvironmentObject var s: Store
    var body: some View {
        let done = s.db.muscleSets, tiers = done.mapValues { Tier(sets: $0) }
        List {
            Section {
                HStack(spacing: 0) {
                    ForEach([false, true], id: \.self) { back in Anatomy(tiers: tiers, back: back).frame(maxWidth: .infinity).frame(height: 330) }
                }.padding(.vertical, 10).listRowBackground(Color.stage)
            }
            Section {
                ForEach(Library.order.filter { $0 != "Кардіо" }.sorted { (done[$0] ?? 0) > (done[$1] ?? 0) }, id: \.self) { m in
                    let n = done[m] ?? 0, tier = Tier(sets: n)
                    HStack(spacing: 12) {
                        Badge(tier: tier).frame(width: 64, height: 52)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack { Text(m).font(.headline); Spacer(minLength: 4); Text(tier.title).font(.subheadline.bold()).foregroundStyle(Badge.text(tier)) }
                            Track(value: tier.progress(n), style: LinearGradient(colors: [Badge.tones(tier).0.color, Badge.tones(tier).1.color], startPoint: .leading, endPoint: .trailing))
                            Text(tier.next.map { sets(n) + " · " + $0.title.lowercased() + " від \($0.from)" } ?? sets(n)).font(.subheadline).foregroundStyle(Color.quiet).monospacedDigit()
                        }
                    }.accessibilityElement(children: .combine)
                }
            } footer: { Text("Ступінь росте від кількості виконаних робочих підходів. Вага на нього не впливає, а пропуски нічого не знижують.") }.card()
        }
        .journal().navigationTitle("Мої м’язи").navigationBarTitleDisplayMode(.inline)
    }
}
/// Автори сторонніх матеріалів.
struct Credits: View {
    var body: some View {
        List {
            Section("3D-показ вправ") { Text("Модель тіла: MakeHuman, ліцензія CC0. Рухи, м’язи, тренажери й відео створено для Такту.") }.card()
            Section("Схема м’язів") {
                Text("Контури: react-native-body-highlighter 3.2.0, ліцензія MIT.")
                Text(verbatim: Contour.license).font(.footnote.monospaced()).foregroundStyle(Color.quiet)
            }.card()
        }
        .journal().navigationTitle("Використані матеріали").navigationBarTitleDisplayMode(.inline)
    }
}
/// Виміри тіла з останніми записами.
struct Measures: View {
    @EnvironmentObject var s: Store
    static let usual = ["Вага тіла, кг", "Талія, см", "Груди, см", "Плече, см", "Стегно, см"]
    @State private var name = "Вага тіла, кг"
    @State private var value = ""
    var names: [String] { Self.usual + Set(s.db.readings.map(\.name)).subtracting(Self.usual).sorted() }
    var body: some View {
        List {
            Section {
                Picker("Показник", selection: $name) { ForEach(names, id: \.self) { Text($0).tag($0) } }
                HStack {
                    TextField("Значення", text: $value).keyboardType(.decimalPad).monospacedDigit()
                    Button("Записати") { if s.measure(name, value) { value = "" } }.buttonStyle(ChipButton()).disabled((number(value) ?? 0) <= 0)
                }
            }.card()
            Section("Записи") {
                let list = s.db.readings.filter { $0.name == name }.sorted { $0.date > $1.date }
                if list.isEmpty { Text("Даних ще немає.").foregroundStyle(Color.quiet) }
                ForEach(list) { r in
                    LabeledContent(label(r.date, "d MMMM yyyy"), value: ua(r.value)).monospacedDigit()
                        .swipeActions { Button("Видалити", role: .destructive) { s.db.readings.removeAll { $0.id == r.id } } }
                }
            }.card()
        }.journal().navigationTitle("Виміри").navigationBarTitleDisplayMode(.inline)
    }
}
extension Store {
    /// Записує вимір і додає його графік на панель.
    @discardableResult func measure(_ name: String, _ text: String) -> Bool {
        guard let n = number(text), n > 0 else { return false }
        db.readings.append(Reading(name, n))
        if !db.cards.contains(name) { db.cards.append(name) }
        return true
    }
}
/// Панель графіків: вага, виміри, частота й обсяг.
struct Dashboard: View {
    @EnvironmentObject var s: Store
    static let training = ["Тренування за тиждень", "Обсяг за тиждень"]
    @State private var adding: String?
    @State private var value = ""
    @State private var large = Set<String>()
    var body: some View {
        let free = (Self.training + Set(s.db.readings.map(\.name) + Measures.usual).sorted()).filter { !s.db.cards.contains($0) }
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Мої графіки").poster(26).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if !free.isEmpty { Menu { ForEach(free, id: \.self) { k in Button(k) { s.db.cards.append(k) } } } label: { Label("Графік", systemImage: "plus").chip() }.accessibilityLabel("Додати графік") }
            }
            if s.db.cards.isEmpty { Text("Додайте вагу тіла, виміри або обсяг за тиждень.").font(.subheadline).foregroundStyle(Color.quiet) }
            ForEach(s.db.cards, id: \.self) { k in card(k) }
        }
        .alert(adding ?? "", isPresented: Binding(get: { adding != nil }, set: { if !$0 { adding = nil } })) {
            TextField("Значення", text: $value).keyboardType(.decimalPad)
            Button("Скасувати", role: .cancel) { value = "" }
            Button("Записати") { if let k = adding { s.measure(k, value) }; value = "" }
        }
    }
    func points(_ k: String) -> [(date: Date, value: Double)] {
        guard Self.training.contains(k) else { return s.db.readings.filter { $0.name == k }.sorted { $0.date < $1.date }.map { (date: $0.date, value: $0.value) } }
        let weeks = Dictionary(grouping: s.db.history) { calendar.dateInterval(of: .weekOfYear, for: $0.start)?.start ?? $0.start }
        return weeks.map { (date: $0.key, value: k == Self.training[0] ? Double($0.value.count) : $0.value.reduce(0) { $0 + $1.volume }) }.sorted { $0.date < $1.date }.suffix(12)
    }
    func card(_ k: String) -> some View {
        let list = points(k), last = list.last.map { $0.value >= 1000 ? grouped($0.value) : ua(($0.value * 10).rounded() / 10) }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(k).font(.subheadline.weight(.semibold)).foregroundStyle(Color.quiet)
                    if let last { Text(last).digits(42).lineLimit(1).accessibilityLabel("Останнє значення " + last) } else { Text("Даних ще немає").font(.headline) }
                }
                Spacer(minLength: 0)
                if !Self.training.contains(k) { Button { value = ""; adding = k } label: { Image(systemName: "plus") }.buttonStyle(ChipButton()).accessibilityLabel("Записати: " + k) }
                Menu {
                    Button(large.contains(k) ? "Менший графік" : "Більший графік", systemImage: "arrow.up.left.and.arrow.down.right") { if large.remove(k) == nil { large.insert(k) } }
                    Button("Вище", systemImage: "arrow.up") { move(k, -1) }.disabled(s.db.cards.first == k)
                    Button("Нижче", systemImage: "arrow.down") { move(k, 1) }.disabled(s.db.cards.last == k)
                    Button("Сховати", systemImage: "eye.slash") { s.db.cards.removeAll { $0 == k } }
                } label: { Image(systemName: "ellipsis").chip() }.accessibilityLabel("Дії з графіком " + k)
            }
            if !list.isEmpty { plot(k, list).frame(height: large.contains(k) ? 300 : 160) }
        }.slab()
    }
    func plot(_ k: String, _ list: [(date: Date, value: Double)]) -> some View {
        let top = list.map(\.value).max() ?? 1, least = list.map(\.value).min() ?? 0
        let floor = Self.training.contains(k) ? 0 : max(0, least - max(0.5, (top - least) * 0.3))
        return Chart(list, id: \.date) { p in
            if list.count > 1 {
                AreaMark(x: .value("Дата", p.date), yStart: .value("Низ", floor), yEnd: .value(k, p.value)).interpolationMethod(.monotone)
                    .foregroundStyle(LinearGradient(colors: [Color.plot.opacity(0.45), Color.plot.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Дата", p.date), y: .value(k, p.value)).interpolationMethod(.monotone).lineStyle(StrokeStyle(lineWidth: 3.5, lineCap: .round)).foregroundStyle(Color.plot)
            }
            if list.count == 1 || p.date == list.last?.date { PointMark(x: .value("Дата", p.date), y: .value(k, p.value)).symbolSize(110).foregroundStyle(Color.brand) }
        }
        .chartYScale(domain: floor...max(floor + 1, top + (top - floor) * 0.12))
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) { _ in AxisGridLine().foregroundStyle(Color.line); AxisValueLabel() } }
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { v in AxisValueLabel { if let d = v.as(Date.self) { Text(label(d, "d MMM")) } } } }
    }
    func move(_ k: String, _ d: Int) {
        guard let i = s.db.cards.firstIndex(of: k), s.db.cards.indices.contains(i + d) else { return }
        s.db.cards.swapAt(i, i + d)
    }
}
struct Backup: FileDocument {
    static var readableContentTypes: [UTType] { [.json,.commaSeparatedText] }
    var data = Data()
    init() {}
    init(configuration:ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents:data) }
}
struct Importer: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) var dismiss
    @State var pick = false
    @State var data: Data?
    @State var strong: Strong?
    @State var restored: Journal?
    @State var attachments = [String:Data]()
    @State var units = ""
    @State var equalSides = false
    @State var message = ""
    @State var confirm = false
    @State var map = [String:Exercise]()
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("У Strong на iPhone відкрийте Settings → Export Strong Data і збережіть CSV у «Файли».")
                    Button("Вибрати CSV або JSON") { pick = true }.buttonStyle(MainButton())
                    if !message.isEmpty { Text(message).foregroundStyle(Color.quiet) }
                }.card().listRowSeparator(.hidden)
                if data != nil && restored == nil {
                    Section {
                        Picker("Вага у файлі без одиниць", selection: $units) { Text("Уточнити").tag(""); Text("кг").tag("kg"); Text("фунти").tag("lb") }.onChange(of: units) { _, _ in preview() }
                        Toggle("Числа односторонніх вправ однакові для обох боків", isOn: $equalSides).onChange(of: equalSides) { _, _ in preview() }
                    } footer: { Text("Вага гантелей вважається вагою однієї.") }.card()
                }
                if let strong { review(strong) }
                if let restored {
                    Section {
                        LabeledContent("Тренувань", value: "\(restored.history.count)")
                        LabeledContent("Шаблонів", value: "\(restored.plans.count)")
                        LabeledContent("Власних вправ", value: "\(restored.custom.count)")
                        Button("Замінити мій журнал цією копією", role: .destructive) { confirm = true }
                    } header: { Text("Резервна копія") } footer: { Text("Поточні дані буде замінено повністю.") }.card()
                }
            }
            .journal()
            .navigationTitle("Імпорт").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрити") { dismiss() } } }
            .confirmationDialog(restored == nil ? "Додати тренування в журнал?":"Замінити всі поточні дані?",isPresented:$confirm,titleVisibility:.visible) {
                Button(restored == nil ? "Додати":"Замінити",role:restored == nil ? nil:.destructive) {
                    if var j = restored {
                        j.health = false; j.alerts = false
                        let locked = s.locked
                        s.locked = false
                        do {
                            try Archive.apply(attachments,journal:j,store:s)
                        } catch { s.locked = locked; s.errorText = error.localizedDescription }
                    }
                    else if let strong { var j = s.db; j.history += strong.newSessions(j); j.welcome = false; s.db = j }
                    dismiss()
                }
            }
            .fileImporter(isPresented:$pick,allowedContentTypes:[.json,.commaSeparatedText,.plainText]) { r in
                do {
                    let url = try r.get(), access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    strong = nil; restored = nil; map = [:]; units = ""; equalSides = false; data = nil; message = ""
                    let raw = try Data(contentsOf:url)
                    if url.pathExtension.lowercased() == "json" { let parsed = try Archive.decode(raw); restored = parsed.0; attachments = parsed.1 }
                    else { data = raw; preview() }
                } catch { message = error.localizedDescription }
            }
        }
    }
    @ViewBuilder func review(_ strong: Strong) -> some View {
        let new = strong.newSessions(s.db)
        Section("Що буде додано") {
            LabeledContent("Нових тренувань", value: "\(new.count)")
            LabeledContent("Уже є в журналі", value: "\(strong.sessions.count - new.count)")
            LabeledContent("Рядків з помилками", value: "\(strong.errors.count)")
            Button("Імпортувати \(new.count)") { confirm = true }.buttonStyle(MainButton()).disabled(new.isEmpty)
        }.card()
        if !strong.unknown.isEmpty {
            Section {
                ForEach(strong.unknown.sorted(), id: \.self) { title in
                    NavigationLink { Match(title: title) { e in map[title] = e; preview() } } label: { LabeledContent(title, value: "зіставити") }
                }
            } header: { Text("Невідомі вправи") } footer: { Text("Тренування з незіставленими вправами не імпортуються.") }.card()
        }
        if !new.isEmpty {
            Section("Приклади") {
                ForEach(new.prefix(3)) { a in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(a.plan.title + " · " + a.stamp("dd.MM.yyyy HH:mm")).font(.headline)
                        ForEach(a.plan.blocks.prefix(3)) { b in Text(b.ex.name + ": " + b.rows.map { $0.result(b.ex.mode) }.joined(separator: ", ")).font(.subheadline).foregroundStyle(Color.quiet) }
                    }.monospacedDigit()
                }
            }.card()
        }
        if !strong.errors.isEmpty { Section("Помилки") { ForEach(strong.errors.prefix(50), id: \.self) { Text($0).font(.subheadline) } }.card() }
    }
    func preview() {
        guard let data else { return }
        do { strong = try Strong(data,catalog:s.catalog,mapping:map,unit:units,equalSides:equalSides); message = "Нічого ще не записано. Тренування з помилками пропускаються повністю." }
        catch { strong = nil; message = error.localizedDescription }
    }
}

/// Зіставлення назви зі Strong із вправою каталогу.
struct Match: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) private var dismiss
    let title: String
    let choose: (Exercise) -> Void
    @State private var search = ""
    var body: some View {
        List(s.catalog.filter { $0.matches(search) }.sorted { $0.name < $1.name }) { e in
            Button { choose(e); dismiss() } label: {
                VStack(alignment: .leading) { Text(e.name).foregroundStyle(Color.words); Text(e.en + " · " + e.mode.label).font(.subheadline).foregroundStyle(Color.quiet) }
            }.card()
        }
        .journal().searchable(text: $search).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}
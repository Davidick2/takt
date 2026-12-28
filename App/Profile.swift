import SwiftUI
import TaktCore
import Charts
import UniformTypeIdentifiers
import UserNotifications

struct Profile: View {
    @EnvironmentObject var s: Store
    @EnvironmentObject var music: Spotify
    @State private var export = false
    @State private var json = true
    @State private var doc = Backup()
    @State private var undo: UUID?
    var streak: Int { s.db.streak(now: .now, calendar: calendar) }
    /// Кількість занять, після яких з’являється відзнака за регулярність.
    static let medals = [10, 25, 50, 100, 200, 300, 500]
    /// Рівень у кільці, яке заповнюється до наступного рівня.
    var rank: some View {
        let n = s.db.history.count, l = Level(n)
        return HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Color.raised, lineWidth: 9)
                Circle().trim(from: 0, to: Double(n - l.from) / Double(l.to - l.from)).stroke(Color.accentInk, style: StrokeStyle(lineWidth: 9, lineCap: .round)).rotationEffect(.degrees(-90))
                Text("\(l.number)").digits(34).lineLimit(1).minimumScaleFactor(0.5).padding(12)
            }.frame(width: 92, height: 92).padding(4).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                TextField("Ім’я", text: $s.db.name).font(.title.weight(.heavy))
                Text("Рівень \(l.number)").font(.headline).foregroundStyle(Color.accentInk)
                Text("До рівня \(l.number + 1) ще " + plural(l.to - n, "тренування", "тренування", "тренувань")).font(.subheadline).foregroundStyle(Color.quiet)
            }
        }.padding(.vertical, 6)
    }
    var medalRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(Self.medals, id: \.self) { m in
                    let on = m <= s.db.history.count
                    VStack(spacing: 6) {
                        ZStack {
                            Image(systemName: on ? "hexagon.fill" : "hexagon").resizable().scaledToFit().foregroundStyle(on ? Color(red: 0.96, green: 0.74, blue: 0.38) : Color.quiet.opacity(0.5))
                            Text("\(m)").font(.headline.weight(.heavy)).monospacedDigit().foregroundStyle(on ? Color.ink : Color.quiet)
                        }.frame(width: 62, height: 62)
                        Text(on ? "отримано" : "ще \(m - s.db.history.count)").font(.caption).foregroundStyle(Color.quiet)
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Відзнака за \(m) тренувань, " + (on ? "отримано" : "ще \(m - s.db.history.count)"))
                }
            }.padding(.vertical, 4)
        }
    }
    var body: some View {
        List {
            Section {
                rank
                medalRow
                LabeledContent("Завершено тренувань", value: "\(s.db.history.count)").monospacedDigit()
                Stepper(s.db.goal == 0 ? "Ціль на тиждень не задана" : "Ціль на тиждень " + plural(s.db.goal, "день", "дні", "днів"), value: $s.db.goal, in: 0...7)
                if s.db.goal > 0 { Label(streak > 0 ? "Серія " + plural(streak, "тиждень", "тижні", "тижнів") : "Серія почнеться після першого виконаного тижня", systemImage: "flame").monospacedDigit() }
            } footer: { Text("Рівень і відзнаки ростуть лише від кількості тренувань. Вага на них не впливає, дні відпочинку нічого не скасовують.") }.card()
            Measures()
            Section("Зал та інструменти") {
                NavigationLink("Обладнання Basic-Fit") { Gym() }
                NavigationLink("Калькулятор дисків") { Plates() }
                NavigationLink("Конструктор програм") { Builder() }
                if s.db.nutrition { NavigationLink("Харчування") { Nutrition() } }
            }.card()
            settings
            connections
            conflicts
            Section {
                Button("Додати мої 3 дні") { s.setup = true }
                Button("Імпортувати Strong або відновити копію") { s.importFile = true }
                Button("Експорт журналу в CSV") { save(false) }
                Button("Повна копія в JSON") { save(true) }
                ForEach(imports, id: \.id) { x in Button("Відкотити імпорт: \(x.count) занять, \(x.range)") { undo = x.id } }
            } header: { Text("Мої дані") } footer: { Text("Усе зберігається лише на цьому iPhone. Зробіть JSON-копію перед видаленням або перевстановленням застосунку.") }.card()
        }
        .journal()
        .navigationTitle("Профіль")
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
    @ViewBuilder var conflicts: some View {
        if !s.db.conflicts.isEmpty {
            Section {
                ForEach(s.db.conflicts, id: \.revision) { a in
                    DisclosureGroup(a.plan.title + " · " + a.stamp("d MMMM HH:mm")) {
                        ForEach(a.plan.blocks) { b in
                            Text(b.ex.name + ": " + b.rows.map { $0.result(b.ex.mode) + ($0.done ? " ✓" : "") }.joined(separator: ", ")).font(.subheadline)
                        }
                        if let i = s.db.history.firstIndex(where: { $0.id == a.id }) {
                            Button("Узяти цю версію замість збереженої") {
                                do {
                                    var j = s.db
                                    var x = try a.finished(a.end ?? j.history[i].end ?? .now)
                                    x.end = j.history[i].end
                                    j.history[i] = x; j.conflicts.removeAll { $0.revision == a.revision }
                                    s.db = j
                                } catch { s.errorText = error.localizedDescription }
                            }
                        }
                        Button("Залишити поточну версію", role: .destructive) { s.db.conflicts.removeAll { $0.revision == a.revision } }
                    }
                }
            } header: { Text("Звірити зміни з годинника") } footer: { Text("Обидві версії збережено. Підходи не подвоюються.") }.card()
        }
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
/// Виміри тіла та персональні картки графіків.
struct Measures: View {
    @EnvironmentObject var s: Store
    static let training = ["Тренування за тиждень", "Обсяг за тиждень"]
    @State private var name = "Вага тіла, кг"
    @State private var value = ""
    var names: [String] { ["Вага тіла, кг", "Талія, см", "Груди, см", "Плече, см", "Стегно, см"] + Set(s.db.readings.map(\.name)).subtracting(["Вага тіла, кг", "Талія, см", "Груди, см", "Плече, см", "Стегно, см"]).sorted() }
    var body: some View {
        Section("Виміри") {
            Picker("Показник", selection: $name) { ForEach(names, id: \.self) { Text($0).tag($0) } }
            HStack {
                TextField("Значення", text: $value).keyboardType(.decimalPad).monospacedDigit()
                Button("Записати") {
                    guard let n = number(value), n > 0 else { return }
                    s.db.readings.append(Reading(name, n))
                    if !s.db.cards.contains(name) { s.db.cards.append(name) }
                    value = ""
                }.buttonStyle(QuietButton(fill: false)).disabled((number(value) ?? 0) <= 0)
            }
            ForEach(s.db.readings.filter { $0.name == name }.suffix(3).reversed()) { r in
                LabeledContent(label(r.date, "d MMMM yyyy"), value: ua(r.value)).monospacedDigit()
                    .swipeActions { Button("Видалити", role: .destructive) { s.db.readings.removeAll { $0.id == r.id } } }
            }
        }.card()
        Section("Мої графіки") {
            ForEach(s.db.cards, id: \.self) { k in chart(k) }
            let free = (Self.training + Set(s.db.readings.map(\.name)).sorted()).filter { !s.db.cards.contains($0) }
            if !free.isEmpty { Menu("Додати графік") { ForEach(free, id: \.self) { k in Button(k) { s.db.cards.append(k) } } }.frame(minHeight: 44) }
        }.card()
    }
    func points(_ k: String) -> [(date: Date, value: Double)] {
        guard Self.training.contains(k) else { return s.db.readings.filter { $0.name == k }.sorted { $0.date < $1.date }.map { (date: $0.date, value: $0.value) } }
        let weeks = Dictionary(grouping: s.db.history) { calendar.dateInterval(of: .weekOfYear, for: $0.start)?.start ?? $0.start }
        return weeks.map { (date: $0.key, value: k == Self.training[0] ? Double($0.value.count) : $0.value.reduce(0) { $0 + $1.volume }) }.sorted { $0.date < $1.date }.suffix(12)
    }
    func chart(_ k: String) -> some View {
        let list = points(k)
        return DisclosureGroup {
            if list.isEmpty { Text("Даних ще немає.").foregroundStyle(Color.quiet) } else {
                Chart(list, id: \.date) { p in
                    if list.count > 1 { LineMark(x: .value("Дата", p.date), y: .value(k, p.value)) }
                    PointMark(x: .value("Дата", p.date), y: .value(k, p.value))
                }.foregroundStyle(Color.accentInk).chartYScale(domain: .automatic(includesZero: Self.training.contains(k))).frame(height: 180)
            }
            HStack {
                Button("Вище", systemImage: "arrow.up") { move(k, -1) }.disabled(s.db.cards.first == k)
                Button("Нижче", systemImage: "arrow.down") { move(k, 1) }.disabled(s.db.cards.last == k)
                Button("Сховати", systemImage: "eye.slash") { s.db.cards.removeAll { $0 == k } }
            }.buttonStyle(QuietButton()).labelStyle(.titleOnly)
        } label: { LabeledContent(k, value: list.last.map { ua(($0.value * 10).rounded() / 10) } ?? "—").monospacedDigit() }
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
import SwiftUI
import TaktCore

struct Today: View {
    @EnvironmentObject var s: Store
    @State private var search = ""
    @State private var folder = ""
    @State private var archived = false
    @State private var warm = 0
    @State private var edit: Plan?
    @State private var remove: Plan?

    var plans: [Plan] { s.db.plans.filter { !$0.archived } }
    var completed: Set<String> { Set(s.db.history.map { $0.stamp("yyyy-MM-dd") }) }
    var next: (plan: Plan, date: Date)? {
        for i in 0...7 {
            let d = shifted(.now, i)
            if i == 0 && completed.contains(day(d)) { continue }
            if let p = plans.first(where: { $0.day == weekday(d) }) { return (p, d) }
        }
        return plans.first.map { (plan: $0, date: Date.now) }
    }
    var folders: [String] { Set(s.db.plans.map(\.folder)).filter { !$0.isEmpty }.sorted() }
    var shown: [Plan] {
        s.db.plans.filter { p in
            p.archived == archived && (folder.isEmpty || p.folder == folder)
                && (search.isEmpty || p.title.localizedStandardContains(search) || p.blocks.contains { $0.ex.matches(search) })
        }
    }
    var body: some View {
        List {
            Section { week }.card()
            if let a = s.db.active { resume(a) }
            else if let next { upcoming(next.plan, next.date) }
            if s.db.welcome && s.db.plans.isEmpty { welcome }
            Section {
                Button("Порожнє тренування", systemImage: "plus.circle") { s.start(Plan("Вільне тренування")) }
                    .frame(minHeight: 44).disabled(s.db.active != nil)
            }.card()
            templates
        }
        .journal()
        .navigationTitle("Сьогодні")
        .sheet(item: $edit) { p in NavigationStack { Editor(plan: p) } }
        .confirmationDialog("Видалити шаблон?", isPresented: Binding(get: { remove != nil }, set: { if !$0 { remove = nil } }), titleVisibility: .visible, presenting: remove) { p in
            Button("Видалити «\(p.title)»", role: .destructive) { s.db.plans.removeAll { $0.id == p.id } }
        } message: { _ in Text("Виконані тренування залишаться в історії.") }
    }

    var week: some View {
        let start = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let dates = (0..<7).map { shifted(start, $0) }
        let done = dates.filter { completed.contains(day($0)) }.count
        let planned = Set(plans.map(\.day)).subtracting([0]).count
        let goal = s.db.goal > 0 ? s.db.goal : planned
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    let d = dates[i], finished = completed.contains(day(d)), plan = plans.contains { $0.day == i + 1 }
                    let today = calendar.isDateInToday(d)
                    VStack(spacing: 4) {
                        Text(shortDays[i]).font(.caption.weight(.medium)).foregroundStyle(Color.quiet)
                        Text(label(d, "d")).font(.body.weight(today ? .bold : .regular)).monospacedDigit()
                            .frame(minWidth: 34, minHeight: 34)
                            .overlay(Circle().stroke(today ? Color.accentInk : .clear, lineWidth: 2))
                        ZStack {
                            if finished { Image(systemName: "checkmark").font(.caption.bold()) }
                            else if plan { Circle().frame(width: 6, height: 6) }
                        }
                        .frame(height: 12).foregroundStyle(Color.accentInk)
                    }
                    .frame(maxWidth: .infinity)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label(d, "EEEE d MMMM") + (today ? ", сьогодні" : "") + (finished ? ", виконано" : (plan ? ", заплановано" : "")))
                }
            }
            HStack(spacing: 8) {
                Mark(progress: goal > 0 ? Double(done) / Double(goal) : (done > 0 ? 1 : 0))
                Text(goal > 0 ? "Цього тижня \(done) із \(goal)" : "Цього тижня \(done)").font(.subheadline).foregroundStyle(Color.quiet).monospacedDigit()
            }
        }
        .padding(.vertical, 4)
    }
    func resume(_ a: Session) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("Незавершене тренування").font(.subheadline).foregroundStyle(Color.quiet)
                Text(a.current?.ex.name ?? a.plan.title).font(.title2.bold())
                Text(nextLabel(a)).monospacedDigit()
                Button("Продовжити") { s.show = true }.buttonStyle(MainButton())
            }.padding(.vertical, 6)
        }.card()
    }
    func upcoming(_ p: Plan, _ d: Date) -> some View {
        let today = calendar.isDateInToday(d)
        let strength = p.blocks.filter { $0.ex.mode != .cardio }.count
        let walk = p.blocks.filter { $0.ex.mode == .cardio }.flatMap(\.rows).compactMap { Int($0.reps) }.reduce(0, +) / 60
        let times = s.db.history.filter { $0.original.id == p.id }.map { $0.elapsed(.now) }.filter { $0 > 0 }.sorted()
        return Section {
            VStack(alignment: .leading, spacing: 10) {
                Text((today && p.day > 0 ? weekdays[p.day] + " · " : "") + p.title).font(.title.bold()).fixedSize(horizontal: false, vertical: true)
                if !today { Label("Наступне заняття " + label(d, "EEEE, d MMMM"), systemImage: "calendar").font(.subheadline).foregroundStyle(Color.quiet) }
                Text(summary(strength, p.count, walk)).monospacedDigit()
                if times.count >= 3 { Text("Зазвичай триває " + duration(times[times.count / 2])).foregroundStyle(Color.quiet) }
                if !p.level.isEmpty || !p.note.isEmpty { Text([p.level, p.note].filter { !$0.isEmpty }.joined(separator: " · ")).foregroundStyle(Color.quiet) }
                Button(warm > 0 ? "Почати з розминки \(warm) хв" : (today ? "Почати" : "Провести сьогодні")) { s.start(p, warm: warm * 60); warm = 0 }
                    .buttonStyle(MainButton()).accessibilityIdentifier("start")
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(p.blocks.prefix(3)) { b in
                        Text(b.ex.name + " · " + sets(b.rows.filter { $0.kind != "W" }.count)).foregroundStyle(Color.quiet)
                    }
                    if p.blocks.count > 3 { Text("і ще \(p.blocks.count - 3)").foregroundStyle(Color.quiet) }
                }.font(.subheadline)
                Menu {
                    Button("Без розминки") { warm = 0 }
                    ForEach([5, 8, 10, 15], id: \.self) { n in Button("\(n) хв") { warm = n } }
                } label: {
                    Label(warm == 0 ? "Загальна розминка пропущена" : "Загальна розминка \(warm) хв", systemImage: "timer").frame(minHeight: 44)
                }
            }.padding(.vertical, 6)
        }.card()
    }
    func summary(_ strength: Int, _ count: Int, _ walk: Int) -> String {
        var parts = [plural(strength, "силова вправа", "силові вправи", "силових вправ"), sets(count)]
        if walk > 0 { parts.append("\(walk) хв ходьби") }
        return parts.joined(separator: " · ")
    }
    var welcome: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Text("З чого почнемо?").font(.title2.bold())
                Button("Додати мої 3 дні") { s.setup = true }.buttonStyle(MainButton())
                Button("Почати з нуля") { s.db.welcome = false; edit = Plan("Новий день") }.buttonStyle(QuietButton())
                Button("Імпортувати Strong") { s.importFile = true }.buttonStyle(QuietButton())
                Text("Усе це є й пізніше у вкладці «Профіль».").font(.subheadline).foregroundStyle(Color.quiet)
            }.padding(.vertical, 6)
        }.card()
    }
    var templates: some View {
        Section {
            if s.db.plans.count > 3 {
                TextField("Знайти шаблон або вправу", text: $search).frame(minHeight: 44)
            }
            if !folders.isEmpty {
                Picker("Папка", selection: $folder) {
                    Text("Усі").tag("")
                    ForEach(folders, id: \.self) { Text($0).tag($0) }
                }
            }
            if s.db.plans.contains(where: \.archived) || archived { Toggle("Показати архів", isOn: $archived) }
            if shown.isEmpty {
                Text(s.db.plans.isEmpty ? "Шаблонів ще немає." : "Нічого не знайдено.").foregroundStyle(Color.quiet)
            }
            ForEach(shown) { p in row(p) }
            Button("Створити шаблон", systemImage: "plus") { edit = Plan("Новий день") }.frame(minHeight: 44)
            NavigationLink { Builder() } label: { Label("Конструктор програм", systemImage: "square.stack.3d.up").frame(minHeight: 44) }
        } header: { Text("Мої шаблони").font(.headline).foregroundStyle(Color.words).textCase(nil) }.card()
    }
    func row(_ p: Plan) -> some View {
        let last = s.db.history.filter { $0.original.id == p.id }.max { $0.start < $1.start }
        return HStack(spacing: 4) {
            Button { if p.archived || s.db.active != nil { edit = p } else { s.start(p) } } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text((p.day > 0 ? weekdays[p.day] + " · " : "") + p.title).font(.headline).foregroundStyle(Color.words)
                    Text(p.blocks.prefix(3).map(\.ex.name).joined(separator: ", ")).font(.subheadline).foregroundStyle(Color.quiet).lineLimit(2)
                    Text(last.map { "Востаннє " + $0.stamp("d MMMM") } ?? "Ще не виконано").font(.subheadline).foregroundStyle(Color.quiet)
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.accessibilityHint(p.archived || s.db.active != nil ? "Відкриває редактор" : "Починає тренування")
            Menu {
                if !p.archived { Button("Почати", systemImage: "play") { s.start(p) }.disabled(s.db.active != nil) }
                Button("Редагувати", systemImage: "pencil") { edit = p }
                Button("Дублювати", systemImage: "plus.square.on.square") { var c = p.copy(); c.title += " · копія"; edit = c }
                Button(p.archived ? "Повернути з архіву" : "В архів", systemImage: "archivebox") {
                    if let i = s.db.plans.firstIndex(where: { $0.id == p.id }) { s.db.plans[i].archived.toggle() }
                }
                Button("Видалити", systemImage: "trash", role: .destructive) { remove = p }
            } label: { Image(systemName: "ellipsis.circle").font(.title3).frame(width: 44, height: 44) }
                .accessibilityLabel("Дії з шаблоном " + p.title)
        }.buttonStyle(.borderless)
    }
}

struct Setup: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) var dismiss
    @State private var plans = [Plan]()
    @State private var name = ""
    @State private var pick = false
    @State private var report = ""
    /// План без вибраних варіантів, щоб перемикач можна було повернути.
    @State private var pristine = [Plan]()
    /// Перемикачі відмінностей між планом і скрінами Strong.
    @State private var on = Set<String>()
    @State private var options = [Variant]()
    var body: some View {
        NavigationStack {
            List {
                if plans.count == 3 {
                    Section { LabeledContent("Ім’я") { TextField("Ім’я", text: $name).multilineTextAlignment(.trailing) } }.card()
                    if !options.isEmpty { Section {
                        ForEach(options) { o in
                            Toggle(isOn: Binding(get: { on.contains(o.id) }, set: { flip(o, $0) })) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(weekdays[o.day] + " · " + o.title)
                                    Text(o.detail).font(.subheadline).foregroundStyle(Color.quiet)
                                }
                            }
                        }
                    } header: { Text("Відмінності зі скрінів Strong") } footer: { Text("Це цілі, а не виконані підходи. Будь-який рядок нижче можна змінити вручну.") }.card() }
                    ForEach($plans) { $p in
                        Section(weekdays[p.day] + " · " + p.title + " · " + sets(p.count)) {
                            ForEach($p.blocks) { $b in NavigationLink { BlockEdit(b: $b) } label: { Outline(b: b) } }
                        }.card()
                    }
                }
                Section {
                    if !report.isEmpty { Text(report) }
                    Button("Вибрати файл плану (.takt)") { pick = true }.frame(minHeight: 44)
                }.card()
            }
            .journal()
            .navigationTitle("Мої три дні")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Скасувати") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Додати") {
                        var j = s.db
                        j.install(plans)
                        if j.name.isEmpty { j.name = name }
                        s.db = j
                        dismiss()
                    }.disabled(plans.count != 3)
                }
            }
            .onAppear { if plans.isEmpty { load() } }
            .fileImporter(isPresented: $pick, allowedContentTypes: [.data]) { result in
                guard let url = try? result.get() else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                load(url)
            }
        }
    }
    func load(_ file: URL? = Bundle.main.url(forResource: "Days", withExtension: "takt")) {
        on = []
        guard let file else { report = "У цій збірці немає особистого плану. Виберіть файл Days.takt із «Файлів»."; return }
        do {
            let data = try Data(contentsOf: file), extra = Variant.read(data)
            plans = try personal(data)
            pristine = plans; options = extra.list
            if name.isEmpty { name = extra.name }
            let kept = plans.filter { p in s.db.plans.contains { $0.seed == p.seed } }.count
            report = kept > 0 ? "Уже додані дні (\(kept)) не зміняться, ваші правки збережуться." : ""
        } catch { report = "Не вдалося прочитати план. Перевірте, що це файл Days.takt." }
    }
    func flip(_ o: Variant, _ value: Bool) {
        guard let d = pristine.firstIndex(where: { $0.day == o.day }), let k = pristine[d].blocks.firstIndex(where: { $0.ex.id == o.id }) else { return }
        if value { on.insert(o.id) } else { on.remove(o.id) }
        let source = pristine[d].blocks[k]
        let changed = value ? o.apply(source) : source
        if let i = plans[d].blocks.firstIndex(where: { $0.ex.id == o.id }) {
            if let changed { plans[d].blocks[i] = changed } else { plans[d].blocks.remove(at: i) }
        } else if let changed { plans[d].blocks.insert(changed, at: min(k, plans[d].blocks.count)) }
    }
}
struct Outline: View {
    let b: Block
    var body: some View {
        let work = b.rows.filter { $0.kind != "W" }
        VStack(alignment: .leading, spacing: 2) {
            Text((b.group.isEmpty ? "" : b.group + " · ") + b.ex.name).font(.headline)
            if let r = work.first {
                Text(target(r, work.count)).font(.subheadline).foregroundStyle(Color.quiet).monospacedDigit()
            }
            if !b.note.isEmpty { Text(b.note).font(.subheadline).foregroundStyle(Color.quiet) }
        }
    }
    func target(_ r: Row, _ n: Int) -> String {
        switch b.ex.mode {
        case .cardio, .time: return r.result(b.ex.mode)
        default:
            let range = r.low == r.high ? "\(r.low)" : "\(r.low)–\(r.high)"
            let weight = b.ex.mode == .body ? "" : (r.kg.isEmpty ? "вага за підбором · " : (b.ex.mode == .extra ? "+" : "") + r.kg.replacingOccurrences(of: ".", with: ",") + " кг · ")
            return weight + "\(n) × " + range + " · " + clock(r.rest)
        }
    }
}
struct Editor: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) var dismiss
    @State var plan: Plan
    @State private var adding = false
    var body: some View {
        Form {
            Section {
                TextField("Назва", text: $plan.title).font(.headline)
                TextField("Папка (необов’язково)", text: $plan.folder)
                Picker("День", selection: $plan.day) { ForEach(0..<8, id: \.self) { Text(weekdays[$0]).tag($0) } }
                Picker("Навантаження", selection: $plan.level) {
                    ForEach(["", "Легкий день", "Важкий день"], id: \.self) { Text($0.isEmpty ? "Звичайне" : $0).tag($0) }
                }
                TextField("Нотатка", text: $plan.note, axis: .vertical)
            }.card()
            Section {
                ForEach($plan.blocks) { $b in NavigationLink { BlockEdit(b: $b) } label: { Outline(b: b) } }
                    .onMove { plan.blocks.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { plan.blocks.remove(atOffsets: $0) }
                Button("Додати вправи", systemImage: "plus") { adding = true }.frame(minHeight: 44)
            } header: { Text("Вправи · " + sets(plan.count)) } footer: { Text("Щоб змінити порядок, натисніть «Змінити» й перетягніть рядок.") }.card()
        }
        .journal()
        .navigationTitle("Шаблон")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Скасувати") { dismiss() } }
            ToolbarItem(placement: .primaryAction) { EditButton() }
            ToolbarItem(placement: .confirmationAction) {
                Button("Зберегти") {
                    var j = s.db
                    if let i = j.plans.firstIndex(where: { $0.id == plan.id }) { j.plans[i] = plan } else { j.plans.append(plan) }
                    j.welcome = false; s.db = j
                    dismiss()
                }.disabled(plan.title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .sheet(isPresented: $adding) { NavigationStack { Library { plan.blocks += $0.map { Block($0, [starter($0), starter($0), starter($0)]) } } } }
    }
}
/// Порожній рядок нової вправи з типовим діапазоном повторень.
func starter(_ e: Exercise) -> Row {
    var r = Row()
    if e.mode == .cardio { r.reps = "600"; r.rest = 0 }
    if e.mode == .time { r.reps = "30"; r.rest = 60 }
    return r
}
struct BlockEdit: View {
    @Binding var b: Block
    var body: some View {
        Form {
            Section {
                Text(b.ex.en).foregroundStyle(Color.quiet)
                LabeledContent("Облік", value: b.ex.mode.label)
                TextField("Закріплена нотатка, наприклад «Лава 30°»", text: $b.note, axis: .vertical)
                Picker("Суперсет", selection: $b.group) {
                    Text("Немає").tag("")
                    ForEach(["A", "B", "C", "D", "E", "F"], id: \.self) { Text($0).tag($0) }
                }
            } footer: { Text("Вправи з однаковою літерою виконуються по черзі, відпочинок після раунду.") }.card()
            ForEach($b.rows) { $r in
                Section("Рядок \((b.rows.firstIndex { $0.id == r.id } ?? 0) + 1)") {
                    RowEdit(r: $r, mode: b.ex.mode)
                    HStack {
                        Button("Дублювати") { if let j = b.rows.firstIndex(where: { $0.id == r.id }) { b.rows.insert(r.fresh(), at: j + 1) } }
                        Spacer()
                        Button("Видалити", role: .destructive) { let id = r.id; b.rows.removeAll { $0.id == id } }.disabled(b.rows.count < 2)
                    }.buttonStyle(.borderless).frame(minHeight: 44)
                }.card()
            }
            Section { Button("Додати підхід", systemImage: "plus") { b.rows.append(b.rows.last?.fresh() ?? starter(b.ex)) }.frame(minHeight: 44) }.card()
        }
        .journal()
        .navigationTitle(b.ex.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
struct RowEdit: View {
    @Binding var r: Row
    let mode: Mode
    var body: some View {
        Picker("Тип", selection: $r.kind) {
            Text("Звичайний").tag("S"); Text("W · Розминка").tag("W"); Text("D · Дроп-сет").tag("D"); Text("F · До відмови").tag("F")
        }
        if ![Mode.time, .body, .cardio].contains(mode) { field(mode == .sides ? "Ліворуч, кг" : "Вага, кг", $r.kg) }
        if mode == .cardio { LabeledContent("Тривалість") { MinuteInput(seconds: $r.reps).frame(maxWidth: 140) } }
        else { field(mode == .time ? "Тривалість, с" : (mode == .sides ? "Ліворуч, повт." : "Повторення"), $r.reps) }
        if mode == .sides { field("Праворуч, кг", $r.rightKG); field("Праворуч, повт.", $r.right) }
        if mode == .cardio { field("Відстань, км", $r.km); field("Швидкість, км/год", $r.speed); field("Нахил, %", $r.grade) }
        if ![Mode.time, .cardio].contains(mode) {
            Stepper("Діапазон від \(r.low)", value: $r.low, in: 1...max(1, r.high))
            Stepper("Діапазон до \(r.high)", value: $r.high, in: r.low...max(r.low, 999))
            Picker("Запас сил", selection: $r.effort) {
                Text("Не вказано").tag("")
                ForEach(["RIR 0", "RIR 1", "RIR 2", "RIR 3", "RIR 4", "RPE 6", "RPE 7", "RPE 8", "RPE 9", "RPE 10"], id: \.self) { Text($0).tag($0) }
                if !r.effort.isEmpty && !r.effort.hasPrefix("RIR ") && !["RPE 6", "RPE 7", "RPE 8", "RPE 9", "RPE 10"].contains(r.effort) { Text(r.effort).tag(r.effort) }
            }
            Toggle("Техніка добра, є запас", isOn: $r.good)
        }
        Stepper("Відпочинок " + clock(r.rest), value: $r.rest, in: 0...3600, step: 15)
        TextField("Примітка", text: $r.note, axis: .vertical)
    }
    func field(_ title: String, _ text: Binding<String>) -> some View {
        LabeledContent(title) { TextField("—", text: text).keyboardType(.decimalPad).multilineTextAlignment(.trailing).monospacedDigit() }
    }
}

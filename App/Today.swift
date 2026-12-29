import SwiftUI
import TaktCore

struct Today: View {
    @EnvironmentObject var s: Store
    @Environment(\.dynamicTypeSize) private var size
    @State private var search = ""
    @State private var folder = ""
    @State private var archived = false
    @State private var warm = 0
    @State private var edit: Plan?
    @State private var open: Plan?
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
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                week
                if let a = s.db.active { resume(a) }
                else if let next { upcoming(next.plan, next.date) }
                if s.db.welcome && s.db.plans.isEmpty { welcome }
                templates
                Button("Почати порожнє тренування", systemImage: "bolt.fill") { s.start(Plan("Вільне тренування")) }.buttonStyle(QuietButton()).disabled(s.db.active != nil)
            }
            .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
        }
        .background(Color.base.ignoresSafeArea()).foregroundStyle(Color.words)
        .navigationTitle("Сьогодні")
        .sheet(item: $edit) { p in NavigationStack { Editor(plan: p) } }
        .sheet(item: $open) { p in Sketch(plan: p) }
        .confirmationDialog("Видалити шаблон?", isPresented: Binding(get: { remove != nil }, set: { if !$0 { remove = nil } }), titleVisibility: .visible, presenting: remove) { p in
            Button("Видалити «\(p.title)»", role: .destructive) { s.db.plans.removeAll { $0.id == p.id } }
        } message: { _ in Text("Виконані тренування залишаться в історії.") }
    }

    var week: some View {
        let start = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let dates = (0..<7).map { shifted(start, $0) }
        let log = Dictionary(s.db.history.map { ($0.stamp("yyyy-MM-dd"), $0) }, uniquingKeysWith: { a, _ in a })
        let done = dates.filter { log[day($0)] != nil }.count
        let planned = Set(plans.map(\.day)).subtracting([0]).count
        let goal = s.db.goal > 0 ? s.db.goal : planned
        let from = shifted(.now, -7), volume = s.db.history.filter { $0.start >= from }.reduce(0) { $0 + $1.volume }
        return VStack(spacing: 10) {
            HStack(spacing: 5) { ForEach(0..<7, id: \.self) { i in cell(dates[i], i + 1, log[day(dates[i])]) } }
            Flow(spacing: 6) {
                Mark(progress: goal > 0 ? Double(done) / Double(goal) : (done > 0 ? 1 : 0)).scaleEffect(0.7).frame(width: 22, height: 18)
                Text(goal > 0 ? "Цього тижня \(done) із \(goal)" : "Цього тижня \(done)").fontWeight(.semibold).foregroundStyle(Color.words)
                Spacer(minLength: 0)
                if volume > 0 { Text(grouped(volume) + " кг за 7 днів") }
            }
            .font(.footnote).foregroundStyle(Color.quiet).monospacedDigit().padding(.horizontal, 4)
        }
    }
    /// День тижня: виконаний залито кольором тренування, запланований має крапку цього кольору, сьогодні обведено.
    func cell(_ d: Date, _ n: Int, _ log: Session?) -> some View {
        let plan = plans.first { $0.day == n }, today = calendar.isDateInToday(d), hue = (log?.original ?? plan).map(Hue.of)
        return VStack(spacing: 2) {
            Text(shortDays[n - 1]).font(.caption.weight(.medium))
            Text(label(d, "d")).digits(24).foregroundStyle(log != nil ? Color.white : (today || plan != nil ? Color.words : Color.quiet))
            ZStack {
                if log != nil { Image(systemName: "checkmark").font(.caption2.weight(.black)) }
                else if let hue { Capsule().fill(hue.mark).frame(width: 16, height: 5) }
            }.frame(height: 10)
        }
        .foregroundStyle(log != nil ? Color.white : Color.quiet)
        .padding(.vertical, 7).frame(maxWidth: .infinity)
        .background { if log != nil, let hue { RoundedRectangle(cornerRadius: 16, style: .continuous).fill(hue.fill) } else { RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.panel) } }
        .overlay { if today { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.words, lineWidth: 2) } }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(d, "EEEE d MMMM") + (today ? ", сьогодні" : "") + (log != nil ? ", виконано" : (plan != nil ? ", заплановано" : "")))
    }
    func resume(_ a: Session) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Незавершене тренування").font(.subheadline.weight(.semibold)).opacity(0.9)
                    Text(a.current?.ex.name ?? a.plan.title).poster(30).fixedSize(horizontal: false, vertical: true)
                    Text(nextLabel(a)).font(.headline).monospacedDigit()
                }
                Spacer(minLength: 0)
                if let e = a.current?.ex, !size.isAccessibilitySize { Pose(e: e).frame(width: 130, height: 130).lit().accessibilityHidden(true) }
            }
            Button("Продовжити") { s.show = true }.buttonStyle(MainButton(fill: .white))
        }.flood(Hue.of(a.original))
    }
    /// Афіша дня: колір дня, велика фігура, назва й старт.
    func upcoming(_ p: Plan, _ d: Date) -> some View {
        let today = calendar.isDateInToday(d)
        let strength = p.blocks.filter { $0.ex.mode != .cardio }.count
        let walk = p.blocks.filter { $0.ex.mode == .cardio }.flatMap(\.rows).compactMap { Int($0.reps) }.reduce(0, +) / 60
        let times = s.db.history.filter { $0.original.id == p.id }.map { $0.elapsed(.now) }.filter { $0 > 0 }.sorted()
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(today ? "Сьогодні за планом" : "Далі, " + label(d, "EEEE, d MMMM")).font(.subheadline.weight(.semibold)).opacity(0.9)
                    Text(p.title).poster(36).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text(summary(strength, p.count, walk)).font(.subheadline.weight(.medium)).monospacedDigit().fixedSize(horizontal: false, vertical: true)
                    if times.count >= 3 { Text("Зазвичай " + duration(times[times.count / 2])).font(.subheadline.weight(.medium)) }
                    if !p.level.isEmpty || !p.note.isEmpty { Text([p.level, p.note].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline) }
                }.padding(.top, 10)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    actions(p, glass: true)
                    if let e = p.blocks.first?.ex, !size.isAccessibilitySize { Pose(e: e).frame(width: 146, height: 146).lit().padding(.top, -18).padding(.trailing, -4).accessibilityHidden(true).allowsHitTesting(false) }
                }
            }
            Button(warm > 0 ? "Почати з розминки \(warm) хв" : (today ? "Почати" : "Провести сьогодні")) { s.start(p, warm: warm * 60); warm = 0 }
                .buttonStyle(MainButton(fill: .white)).accessibilityIdentifier("start")
            if !size.isAccessibilitySize {
                Button { open = p } label: { Lineup(blocks: p.blocks).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("Вправи: " + p.blocks.map(\.ex.name).joined(separator: ", ")).accessibilityHint("Відкриває перегляд дня")
            }
            Menu {
                Button("Без розминки") { warm = 0 }
                ForEach([5, 8, 10, 15], id: \.self) { n in Button("\(n) хв") { warm = n } }
            } label: {
                Label(warm == 0 ? "Додати загальну розминку" : "Загальна розминка \(warm) хв", systemImage: "thermometer.sun.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Color.white).frame(minHeight: 44).contentShape(Rectangle())
            }.padding(.bottom, -8)
        }.flood(Hue.of(p))
    }
    func summary(_ strength: Int, _ count: Int, _ walk: Int) -> String {
        var parts = [plural(strength, "силова вправа", "силові вправи", "силових вправ"), sets(count)]
        if walk > 0 { parts.append("\(walk) хв ходьби") }
        return parts.map(solid).joined(separator: " · ")
    }
    var welcome: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 0) {
                    ForEach(["squat", "bench", "lat"], id: \.self) { id in
                        if let e = Exercise.all.first(where: { $0.id == id }) { Pose(e: e).frame(maxWidth: .infinity).frame(height: 120).lit() }
                    }
                }.accessibilityHidden(true)
                Text("З чого почнемо?").poster(34)
                Button("Додати мої 3 дні") { s.setup = true }.buttonStyle(MainButton(fill: .white))
            }.flood(Hue.all[1])
            Button("Почати з нуля") { s.db.welcome = false; edit = Plan("Новий день") }.buttonStyle(QuietButton())
            Button("Імпортувати Strong") { s.importFile = true }.buttonStyle(QuietButton())
            Text("Усе це є й пізніше в налаштуваннях профілю.").font(.subheadline).foregroundStyle(Color.quiet)
        }
    }
    var templates: some View {
        let hidden = s.db.plans.contains(where: \.archived) || archived
        return VStack(alignment: .leading, spacing: 12) {
            Flow(spacing: 8) {
                Text(archived ? "Архів" : (folder.isEmpty ? "Мої дні" : folder)).poster(28).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button { edit = Plan("Новий день") } label: { Label("Новий", systemImage: "plus") }.buttonStyle(ChipButton()).accessibilityLabel("Створити шаблон")
                NavigationLink { Builder() } label: { Image(systemName: "wand.and.stars") }.buttonStyle(ChipButton()).accessibilityLabel("Конструктор програм")
                if !folders.isEmpty || hidden {
                    Menu {
                        if !folders.isEmpty { Picker("Папка", selection: $folder) { Text("Усі папки").tag(""); ForEach(folders, id: \.self) { Text($0).tag($0) } } }
                        if hidden { Toggle("Показати архів", isOn: $archived) }
                    } label: { Image(systemName: "folder").chip() }.accessibilityLabel("Папки й архів")
                }
            }
            if s.db.plans.count > 3 {
                TextField("Знайти шаблон або вправу", text: $search).padding(.horizontal, 14).frame(minHeight: 44).background(Color.raised, in: RoundedRectangle(cornerRadius: 15))
            }
            if shown.isEmpty { Text(s.db.plans.isEmpty ? "Шаблонів ще немає." : "Нічого не знайдено.").foregroundStyle(Color.quiet) }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: size.isAccessibilitySize ? 1 : 2), spacing: 12) { ForEach(shown) { p in tile(p) } }
        }.padding(.top, 4)
    }
    /// Картка дня: його колір, назва, обсяг роботи й фігура першої вправи.
    func tile(_ p: Plan) -> some View {
        let last = s.db.history.filter { $0.original.id == p.id }.max { $0.start < $1.start }
        return Button { open = p } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(p.title).poster(23).lineLimit(3).minimumScaleFactor(0.8).padding(.trailing, 40)
                Text(plural(p.blocks.count, "вправа", "вправи", "вправ") + " · " + sets(p.count)).font(.footnote.weight(.semibold)).monospacedDigit()
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: 0) {
                    Text(last.map { ago($0.start) } ?? (p.day > 0 ? weekdays[p.day].lowercased() : "ще не було")).font(.footnote.weight(.medium)).opacity(0.9).lineLimit(2)
                    Spacer(minLength: 0)
                    if let e = p.blocks.first?.ex, !size.isAccessibilitySize { Pose(e: e).frame(width: 96, height: 96).lit().padding(.trailing, -8).padding(.bottom, -8).accessibilityHidden(true) }
                }
            }.multilineTextAlignment(.leading).frame(minHeight: size.isAccessibilitySize ? 0 : 172, alignment: .topLeading).flood(Hue.of(p), 14)
        }
        .buttonStyle(.plain).accessibilityLabel(p.title + ", " + plural(p.blocks.count, "вправа", "вправи", "вправ")).accessibilityHint("Відкриває перегляд дня")
        .overlay(alignment: .topTrailing) { actions(p, glass: true).padding(.top, 4).padding(.trailing, 6) }
    }
    func actions(_ p: Plan, glass: Bool = false) -> some View {
        Menu {
            if !p.archived { Button("Почати", systemImage: "play") { s.start(p) }.disabled(s.db.active != nil) }
            Button("Редагувати", systemImage: "pencil") { edit = p }
            Button("Дублювати", systemImage: "plus.square.on.square") { var c = p.copy(); c.title += " · копія"; edit = c }
            Button(p.archived ? "Повернути з архіву" : "В архів", systemImage: "archivebox") {
                if let i = s.db.plans.firstIndex(where: { $0.id == p.id }) { s.db.plans[i].archived.toggle() }
            }
            Button("Видалити", systemImage: "trash", role: .destructive) { remove = p }
        } label: {
            Image(systemName: "ellipsis").font(.subheadline.bold()).foregroundStyle(glass ? Color.white : Color.words).frame(width: 34, height: 34)
                .background(glass ? Color.white.opacity(0.18) : Color.raised, in: Circle()).frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel("Дії з шаблоном " + p.title)
    }
}
/// Перегляд дня перед початком: усі вправи з цілями.
struct Sketch: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) private var dismiss
    let plan: Plan
    @State private var editing = false
    var p: Plan { s.db.plans.first { $0.id == plan.id } ?? plan }
    var body: some View {
        let p = self.p
        NavigationStack {
            List {
                VStack(alignment: .leading, spacing: 10) {
                    Text(p.title).poster(34).fixedSize(horizontal: false, vertical: true)
                    Text(plural(p.blocks.count, "вправа", "вправи", "вправ") + " · " + sets(p.count)).font(.headline).monospacedDigit()
                    if let last = s.db.history.filter({ $0.original.id == p.id }).max(by: { $0.start < $1.start }) { Text("Востаннє " + ago(last.start) + ", " + last.stamp("d MMMM")).font(.subheadline) }
                    if !p.note.isEmpty { Text(p.note).font(.subheadline) }
                    Lineup(blocks: p.blocks)
                }.flood(Hue.of(p)).plainRow()
                ForEach(p.blocks) { b in NavigationLink { ExercisePage(e: b.ex) } label: { Outline(b: b) }.plainRow() }
            }
            .listStyle(.plain).journal()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button("Почати тренування") {
                    dismiss()
                    Task { try? await Task.sleep(for: .milliseconds(500)); s.start(p) }
                }.buttonStyle(MainButton()).disabled(p.archived || s.db.active != nil || p.blocks.isEmpty).padding(16).background(Color.base)
            }
            .navigationTitle(p.day > 0 ? weekdays[p.day] : "День").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Закрити") }
                ToolbarItem(placement: .primaryAction) { Button("Змінити") { editing = true } }
            }
            .navigationDestination(isPresented: $editing) { Editor(plan: p).navigationBarBackButtonHidden() }
        }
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
        HStack(spacing: 12) {
            Portrait(e: b.ex, size: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text((b.group.isEmpty ? "" : b.group + " · ") + b.ex.name).font(.headline)
                if let r = work.first {
                    Text(target(r, work.count)).font(.subheadline).foregroundStyle(Color.quiet).monospacedDigit()
                }
                if !b.note.isEmpty { Text(b.note).font(.subheadline).foregroundStyle(Color.quiet) }
            }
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

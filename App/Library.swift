import SwiftUI
import TaktCore
import PhotosUI
import AVKit

struct Library: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) private var dismiss
    var similar: Exercise?
    var choose: (([Exercise]) -> Void)?
    init(similar: Exercise? = nil, choose: (([Exercise]) -> Void)? = nil) {
        self.similar = similar; self.choose = choose
    }
    @State private var search = ""
    @State private var muscle = ""
    @State private var gear = ""
    @State private var type = ""
    @State private var mine = false
    @State private var custom = false
    @State private var choosing = false
    /// 0 за абеткою, 1 за частотою, 2 за датою.
    @State private var sort = 0
    @State private var picked = [Exercise]()

    var filtered: [Exercise] {
        s.catalog.filter { e in
            if let similar, similar.id == e.id || similar.muscle != e.muscle || !s.db.gear.contains(e.gear) { return false }
            return e.matches(search) && (muscle.isEmpty || e.muscle == muscle) && (gear.isEmpty || e.gear == gear) && (type.isEmpty || e.mode.label == type) && (!mine || s.db.gear.contains(e.gear))
        }
    }
    var plain: Bool { search.isEmpty && muscle.isEmpty && gear.isEmpty && type.isEmpty && !mine && similar == nil }
    struct Group: Identifiable { let id: String; let items: [Exercise] }
    var groups: [Group] {
        let list = filtered.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        if let similar {
            let near = list.filter { $0.motion == similar.motion }, far = list.filter { $0.motion != similar.motion }
            return [Group(id: "Той самий рух", items: near), Group(id: "Та сама група м’язів", items: far)].filter { !$0.items.isEmpty }
        }
        if sort > 0 { return used(list) }
        let letters = Dictionary(grouping: list) { String($0.name.prefix(1)).uppercased() }
        var result = letters.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map { Group(id: $0, items: letters[$0] ?? []) }
        if plain {
            let stars = list.filter { s.db.stars.contains($0.id) }
            var seen = Set<String>(), recent = [Exercise]()
            for a in s.db.history.sorted(by: { $0.start > $1.start }).prefix(4) {
                for b in a.plan.blocks where !s.db.stars.contains(b.ex.id) && seen.insert(b.ex.id).inserted { recent.append(b.ex) }
            }
            if !recent.isEmpty { result.insert(Group(id: "Недавні", items: Array(recent.prefix(6))), at: 0) }
            if !stars.isEmpty { result.insert(Group(id: "Обрані", items: stars), at: 0) }
        }
        return result
    }
    /// Спершу виконані вправи: за кількістю занять або за датою.
    func used(_ list: [Exercise]) -> [Group] {
        var count = [String: Int](), last = [String: Date]()
        for a in s.db.history {
            for b in a.plan.blocks { count[b.ex.id, default: 0] += 1; last[b.ex.id] = max(last[b.ex.id] ?? .distantPast, a.start) }
        }
        let done = list.filter { count[$0.id] != nil }
        let sorted = sort == 1 ? done.sorted { (count[$0.id] ?? 0) > (count[$1.id] ?? 0) } : done.sorted { (last[$0.id] ?? .distantPast) > (last[$1.id] ?? .distantPast) }
        return [Group(id: sort == 1 ? "Найчастіші" : "Останні виконані", items: sorted), Group(id: "Ще не виконані", items: list.filter { count[$0.id] == nil })].filter { !$0.items.isEmpty }
    }
    var body: some View {
        let sections = groups
        ScrollViewReader { proxy in
            List {
                if similar == nil {
                    if search.isEmpty { bodies.plainRow().listRowInsets(EdgeInsets()) }
                    filters.plainRow().listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                }
                if sections.isEmpty {
                    Text(similar == nil ? "Збігів немає. Змініть пошук або створіть власну вправу." : "Немає замін для обладнання вашого залу. Перевірте інвентар у профілі.").foregroundStyle(Color.quiet).plainRow()
                }
                ForEach(sections) { g in
                    Section { ForEach(g.items) { e in cell(e) } } header: { Text(g.id).poster(20).foregroundStyle(Color.words).id("section-" + g.id) }
                        .listRowBackground(Color.base).listRowSeparator(.hidden).listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 26))
                }
            }
            .listStyle(.plain)
            .journal()
            .overlay(alignment: .trailing) { if plain && sort == 0 { index(sections, proxy) } }
        }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Назва українською, EN, ES")
        .navigationTitle(similar == nil ? (choose == nil ? "Вправи" : "Вибір вправ") : "Заміни")
        .toolbar {
            if choose == nil { ToolbarItem(placement: .topBarLeading) { Button("Нова") { custom = true }.accessibilityLabel("Створити власну вправу") } }
            if similar == nil { ToolbarItem(placement: .topBarTrailing) { options } }
            if choose != nil {
                ToolbarItem(placement: .cancellationAction) { Button("Скасувати") { dismiss() } }
                if similar == nil { ToolbarItem(placement: .confirmationAction) { Button("Додати \(picked.count)") { choose?(picked); dismiss() }.disabled(picked.isEmpty) } }
            }
        }
        .sheet(isPresented: $choosing) { NavigationStack { parts } }
        .sheet(isPresented: $custom) { Custom(name: search, motion: similar?.motion ?? "") { e in if choose != nil && similar == nil { picked.append(e) } } }
    }
    static let order = ["Груди", "Спина", "Плечі", "Біцепс", "Трицепс", "Прес", "Квадрицепси", "Сідниці", "Задня поверхня стегна", "Литки", "Задні дельти", "Трапеції", "Передпліччя", "Косі м’язи", "Привідні м’язи", "Кардіо"]
    /// Стрічка частин тіла над списком.
    var bodies: some View {
        let known = Set(s.catalog.map(\.muscle))
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Self.order.filter(known.contains), id: \.self) { m in
                    let on = muscle == m
                    Button { muscle = on ? "" : m } label: {
                        VStack(spacing: 5) {
                            crop(m, 72).clipShape(Circle()).overlay(Circle().strokeBorder(on ? Color.brand : .clear, lineWidth: 3))
                            Text(m).font(.caption.weight(on ? .bold : .medium)).foregroundStyle(on ? Color.accentInk : Color.quiet).lineLimit(1).minimumScaleFactor(0.7).frame(width: 76)
                        }.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel("Фільтр: " + m).accessibilityAddTraits(on ? .isSelected : [])
                }
            }.padding(.horizontal, 16).padding(.vertical, 6)
        }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
    /// Частина фігури, на якій видно потрібну групу.
    func crop(_ m: String, _ side: CGFloat) -> some View {
        ZStack {
            Color.stage
            if m == "Кардіо" { Image(systemName: "heart.fill").font(.largeTitle).foregroundStyle(Color.strain) }
            else { Anatomy(groups: [m: 1], back: Anatomy.rear.contains(m)).frame(width: side * 1.5, height: side * 3).offset(y: (0.5 - Anatomy.center(m)) * side * 3) }
        }
        // Обрізана частина фігури невидима, але без цього ловила дотики сусідніх кнопок.
        .allowsHitTesting(false).frame(width: side, height: side)
    }
    /// Вибір групи м’язів дотиком до фігури. Повторний дотик знімає вибір.
    var parts: some View {
        let known = Set(s.catalog.map(\.muscle)), list = Self.order.filter(known.contains) + known.subtracting(Self.order).sorted()
        return ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 16) {
                ForEach(list, id: \.self) { m in part(m) }
            }.padding(16)
        }
        .background(Color.base.ignoresSafeArea()).foregroundStyle(Color.words)
        .navigationTitle("Частина тіла").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button { choosing = false } label: { Image(systemName: "xmark") }.accessibilityLabel("Закрити") }
            ToolbarItem(placement: .primaryAction) { Button("Усі") { muscle = ""; choosing = false } }
        }
    }
    func part(_ m: String) -> some View {
        let on = muscle == m
        return Button { muscle = on ? "" : m; choosing = false } label: {
            VStack(spacing: 6) {
                crop(m, 100).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(on ? Color.brand : .clear, lineWidth: 3))
                Text(m).font(.subheadline.weight(on ? .bold : .regular)).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel("М’язи: " + m).accessibilityAddTraits(on ? .isSelected : [])
    }
    var filters: some View {
        Flow(spacing: 8) {
            Button { choosing = true } label: { wide(muscle.isEmpty ? "Усі м’язи" : muscle, !muscle.isEmpty) }.buttonStyle(.plain).accessibilityLabel("Частина тіла, " + (muscle.isEmpty ? "усі" : muscle))
            Menu {
                Picker("Обладнання", selection: $gear) { Text("Усе обладнання").tag(""); ForEach(Set(s.catalog.map(\.gear)).sorted(), id: \.self) { Text($0).tag($0) } }
            } label: { wide(gear.isEmpty ? "Усе обладнання" : gear, !gear.isEmpty) }.accessibilityLabel("Обладнання, " + (gear.isEmpty ? "усе" : gear))
            Menu {
                Picker("Порядок", selection: $sort) { Text("За абеткою").tag(0); Text("Найчастіші").tag(1); Text("Останні виконані").tag(2) }
            } label: {
                Image(systemName: "arrow.up.arrow.down").font(.subheadline.weight(.semibold)).foregroundStyle(sort > 0 ? Color.ink : Color.words)
                    .frame(width: 48, height: 44).background(sort > 0 ? Color.brand : Color.raised, in: Capsule())
            }.accessibilityLabel("Порядок вправ")
        }
    }
    func wide(_ text: String, _ on: Bool) -> some View {
        Text(text).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(on ? Color.ink : Color.words).background(on ? Color.brand : Color.raised, in: Capsule()).contentShape(Rectangle())
    }
    /// Рідші фільтри в меню вгорі.
    var options: some View {
        Menu {
            Toggle("Лише обладнання мого залу", isOn: $mine)
            Picker("Облік", selection: $type) { Text("Будь-який облік").tag(""); ForEach(Set(Mode.allCases.map(\.label)).sorted(), id: \.self) { Text($0).tag($0) } }
            if choose != nil { Button("Створити власну вправу", systemImage: "plus") { custom = true } }
            if !(muscle.isEmpty && gear.isEmpty && type.isEmpty && !mine) { Button("Скинути фільтри", systemImage: "xmark") { muscle = ""; gear = ""; type = ""; mine = false } }
        } label: { Image(systemName: mine || !type.isEmpty ? "line.3.horizontal.decrease.circle.fill" : "ellipsis").frame(minWidth: 30, minHeight: 44) }.accessibilityLabel("Інші фільтри")
    }
    /// Алфавітний покажчик. Рух пальцем переходить між літерами.
    func index(_ sections: [Group], _ proxy: ScrollViewProxy) -> some View {
        let letters = sections.map(\.id).filter { $0.count == 1 }
        return GeometryReader { g in
            VStack(spacing: 0) {
                ForEach(letters, id: \.self) { Text($0).font(.caption2.weight(.semibold)).foregroundStyle(Color.accentInk).frame(maxWidth: .infinity, maxHeight: .infinity) }
            }
            .frame(height: min(g.size.height, CGFloat(letters.count) * 18))
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let height = min(g.size.height, CGFloat(letters.count) * 18), top = (g.size.height - height) / 2
                let i = Int((v.location.y - top) / max(1, height) * CGFloat(letters.count))
                if letters.indices.contains(i) { proxy.scrollTo("section-" + letters[i], anchor: .top) }
            })
        }
        .frame(width: 18)
        .accessibilityHidden(true)
    }
    @ViewBuilder func cell(_ e: Exercise) -> some View {
        if choose != nil {
            Button {
                if similar != nil { choose?([e]); dismiss() }
                else if let i = picked.firstIndex(where: { $0.id == e.id }) { picked.remove(at: i) } else { picked.append(e) }
            } label: { row(e) }
        } else { NavigationLink { ExercisePage(e: e) } label: { row(e) } }
    }
    func row(_ e: Exercise) -> some View {
        let last = s.db.past(e).first?.best
        return HStack(spacing: 14) {
            Portrait(e: e, size: 84)
            VStack(alignment: .leading, spacing: 5) {
                Text(e.name).font(.headline).foregroundStyle(Color.words).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) { Circle().fill(Color.strain).frame(width: 8, height: 8); Text(e.muscle + " · " + e.gear.lowercased()).lineLimit(1).minimumScaleFactor(0.8) }.font(.subheadline).foregroundStyle(Color.quiet)
                if let last { Text(best(last, e.mode)).font(.subheadline.weight(.bold)).foregroundStyle(Color.words).monospacedDigit().lineLimit(1).accessibilityLabel("Востаннє " + best(last, e.mode)) }
            }.multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if s.db.stars.contains(e.id) { Image(systemName: "star.fill").font(.footnote).foregroundStyle(Color.record).accessibilityLabel("В обраних") }
            if let i = picked.firstIndex(where: { $0.id == e.id }) {
                Text("\(i + 1)").font(.headline).monospacedDigit().foregroundStyle(Color.ink).frame(width: 32, height: 32).background(Color.action, in: Circle())
            }
        }.contentShape(Rectangle())
    }
}
struct Custom: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) private var dismiss
    @State var name: String
    @State var motion: String
    var made: (Exercise) -> Void = { _ in }
    @State private var gear = ""
    @State private var muscle = ""
    @State private var en = ""
    @State private var es = ""
    @State private var cue = ""
    @State private var mode = Mode.load
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Назва й хват", text: $name)
                    TextField("Англійська назва", text: $en)
                    TextField("Іспанська назва", text: $es)
                }.card()
                Section {
                    choice("Основні м’язи", $muscle, s.catalog.map(\.muscle))
                    choice("Обладнання", $gear, s.catalog.map(\.gear))
                    choice("Напрям руху", $motion, s.catalog.map(\.motion))
                    Picker("Облік", selection: $mode) { ForEach(Mode.allCases, id: \.self) { Text($0.label).tag($0) } }
                } footer: { Text("Для гантелей «Пара» означає вагу однієї й однакові повторення обох рук.") }.card()
                Section { TextField("Нотатка про техніку", text: $cue, axis: .vertical) }.card()
            }
            .journal()
            .navigationTitle("Власна вправа").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Скасувати") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Створити") {
                        let e = Exercise([UUID().uuidString, name, en, es, muscle, "", gear, motion.isEmpty ? name : motion, cue, "", mode.rawValue])
                        s.db.custom.append(e); made(e); dismiss()
                    }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || muscle.isEmpty || gear.isEmpty)
                }
            }
        }
    }
    func choice(_ title: String, _ value: Binding<String>, _ list: [String]) -> some View {
        Picker(title, selection: value) { Text("Виберіть").tag(""); ForEach(Set(list + [value.wrappedValue]).filter { !$0.isEmpty }.sorted(), id: \.self) { Text($0).tag($0) } }
    }
}
struct ExercisePage: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) private var dismiss
    let e: Exercise
    @State private var part = 0
    @State private var item: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var player: AVPlayer?
    @State private var error = ""
    @State private var remove = false
    var file: URL { Archive.file(e.id) }
    var body: some View {
        List {
            Picker("Розділ", selection: $part) { Text("Огляд").tag(0); Text("Історія").tag(1); Text("Графік").tag(2); Text("Рекорди").tag(4); Text("Заміни").tag(3) }.pickerStyle(.segmented).plainRow()
            switch part {
            case 0: technique
            case 1: history
            case 2: ProgressSections(ex: e)
            case 4: records
            default: swaps
            }
        }
        .listStyle(.plain).journal()
        .navigationTitle(e.name).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                let on = s.db.stars.contains(e.id)
                Button { if on { s.db.stars.remove(e.id) } else { s.db.stars.insert(e.id) } } label: { Image(systemName: on ? "star.fill" : "star") }.accessibilityLabel(on ? "Прибрати з обраних" : "Додати в обрані")
            }
        }
        .onAppear(perform: media)
        .onChange(of: item) { _, v in
            guard let v else { return }
            Task {
                do {
                    guard let d = try await v.loadTransferable(type: Data.self) else { throw Failure.format }
                    try d.write(to: file, options: .atomic); media()
                } catch { self.error = "Не вдалося додати файл. " + error.localizedDescription }
                item = nil
            }
        }
    }
    @ViewBuilder var technique: some View {
        let g = e.guide
        Demo(e: e).plainRow()
        VStack(alignment: .leading, spacing: 6) {
            Text(e.name).poster(30).fixedSize(horizontal: false, vertical: true)
            Text([e.en, e.gear, e.mode.label].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).foregroundStyle(Color.quiet)
        }.plainRow()
        if let top = s.db.past(e).compactMap(\.best).max(by: { (number($0.kg) ?? 0, Int($0.reps) ?? 0) < (number($1.kg) ?? 0, Int($1.reps) ?? 0) }) {
            HStack(spacing: 12) {
                Image(systemName: "trophy.fill").font(.title2)
                VStack(alignment: .leading, spacing: 0) { Text("Найкращий підхід").font(.subheadline.weight(.semibold)); Text(best(top, e.mode)).digits(34).lineLimit(1).minimumScaleFactor(0.6) }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.ink).padding(.horizontal, 18).padding(.vertical, 12)
            .background(LinearGradient(colors: [Color(red: 1, green: 0.85, blue: 0.42), Color(red: 1, green: 0.72, blue: 0.16)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .accessibilityElement(children: .ignore).accessibilityLabel("Найкращий підхід " + best(top, e.mode)).plainRow()
        }
        if !g.steps.isEmpty {
            heading("Інструкції")
            ForEach(g.steps.indices, id: \.self) { i in line("\(i + 1)", g.steps[i], Color.brand) }
        }
        if !g.mistakes.isEmpty {
            heading("Типові помилки")
            ForEach(g.mistakes, id: \.self) { line("!", $0, Color(red: 1, green: 0.78, blue: 0.24)) }
        }
        heading("М’язи")
        BodyMap(work: e.work).plainRow()
        role("Основні", e.muscle, 0xE0301C)
        if !e.secondary.isEmpty { role("Допоміжні", e.secondary, 0xF58A45) }
        heading("Моє фото або відео")
        Group {
            if let photo { Image(uiImage: photo).resizable().scaledToFit().accessibilityLabel("Власне фото вправи") }
            if let player { VideoPlayer(player: player).frame(height: 220) }
            PhotosPicker(photo == nil && player == nil ? "Додати фото або відео" : "Замінити файл", selection: $item, matching: .any(of: [.images, .videos])).frame(minHeight: 44)
            if photo != nil || player != nil { Button("Прибрати файл", role: .destructive) { try? FileManager.default.removeItem(at: file); photo = nil; player = nil } }
            if !error.isEmpty { Text(error).foregroundStyle(Color.record) }
        }.plainRow()
        if s.db.custom.contains(where: { $0.id == e.id }) {
            Section { Button("Видалити власну вправу", role: .destructive) { remove = true } } footer: { Text("Записи в журналі й шаблонах залишаться.") }.plainRow()
                .confirmationDialog("Видалити вправу з каталогу?", isPresented: $remove, titleVisibility: .visible) {
                    Button("Видалити", role: .destructive) { s.db.custom.removeAll { $0.id == e.id }; dismiss() }
                }
        }
    }
    func heading(_ text: String) -> some View { Text(text).poster(24).padding(.top, 14).accessibilityAddTraits(.isHeader).plainRow() }
    func line(_ mark: String, _ text: String, _ color: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(mark).font(.subheadline.weight(.heavy)).foregroundStyle(Color.ink).frame(width: 28, height: 28).background(color, in: Circle()).dynamicTypeSize(...DynamicTypeSize.xLarge)
            Text(text).padding(.top, 3).fixedSize(horizontal: false, vertical: true)
        }.accessibilityElement(children: .combine).plainRow()
    }
    func role(_ name: String, _ list: String, _ color: UInt32) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(Tone(color).color).frame(width: 11, height: 11)
            Text(name).foregroundStyle(Color.quiet)
            Spacer(minLength: 12)
            Text(list).multilineTextAlignment(.trailing)
        }.accessibilityElement(children: .combine).plainRow()
    }
    /// Найвищі показники вправи за весь журнал.
    @ViewBuilder var records: some View {
        let past = s.db.past(e), rows = past.flatMap(\.working)
        if rows.isEmpty { Text("Рекорди з’являться після першого виконання цієї вправи.").foregroundStyle(Color.quiet).plainRow() }
        else {
            heading("Особисті рекорди")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .top)], spacing: 12) {
                ForEach(top(past, rows), id: \.0) { r in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(r.1).digits(32).lineLimit(1).minimumScaleFactor(0.5)
                        Text(r.0).font(.subheadline.weight(.medium)).foregroundStyle(Color.quiet).lineLimit(2, reservesSpace: true)
                    }.slab(16).accessibilityElement(children: .combine)
                }
            }.plainRow()
        }
    }
    func top(_ past: [Block], _ rows: [Row]) -> [(String, String)] {
        var r = [(String, String)]()
        if ![Mode.body, .time, .cardio].contains(e.mode) {
            if let x = rows.max(by: { (number($0.kg) ?? 0) < (number($1.kg) ?? 0) }) { r.append(("Найбільша вага", best(x, e.mode))) }
            if let x = rows.max(by: { $0.volume(e.mode) < $1.volume(e.mode) }) { r.append(("Найбільший обсяг підходу", best(x, e.mode))) }
            if let v = past.map(\.volume).max(), v > 0 { r.append(("Найбільший обсяг за заняття", grouped(v) + " кг")) }
            if e.mode == .load, e.gear == "Штанга", let v = rows.compactMap(\.estimate).max() { r.append(("Приблизний 1ПМ", ua((v * 10).rounded() / 10) + " кг")) }
        }
        if let x = rows.max(by: { (Int($0.reps) ?? 0) < (Int($1.reps) ?? 0) }) { r.append(([Mode.time, .cardio].contains(e.mode) ? "Найдовше" : "Найбільше повторень", best(x, e.mode))) }
        r.append(("Виконано занять", "\(past.count)"))
        return r
    }
    @ViewBuilder var history: some View {
        let list = s.db.history.filter { $0.plan.blocks.contains { $0.ex.key == e.key } }.sorted { $0.start > $1.start }
        if list.isEmpty { Text("Ця вправа ще не виконувалась. Після першого тренування тут з’являться всі підходи.").foregroundStyle(Color.quiet).plainRow() }
        ForEach(list) { a in
            NavigationLink { Detail(session: a) } label: {
                HStack(alignment: .top, spacing: 14) {
                    RoundedRectangle(cornerRadius: 3).fill(Hue.of(a.original).mark).frame(width: 6)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(a.stamp("d MMMM yyyy")).poster(22)
                        Text(a.plan.title).font(.subheadline).foregroundStyle(Color.quiet)
                        ForEach(a.plan.blocks.filter { $0.ex.key == e.key }) { b in
                            ForEach(b.working) { r in
                                HStack(spacing: 14) { Text("\((b.working.firstIndex { $0.id == r.id } ?? 0) + 1)").foregroundStyle(Color.quiet).frame(minWidth: 16); Text(best(r, e.mode)).fontWeight(.semibold) }
                            }
                        }
                    }
                }.monospacedDigit().padding(.vertical, 6)
            }.listRowBackground(Color.base).listRowSeparator(.hidden)
        }
    }
    @ViewBuilder var swaps: some View {
        let list = s.catalog.filter { $0.id != e.id && $0.muscle == e.muscle && s.db.gear.contains($0.gear) }.sorted { a, b in (a.motion == e.motion ? 0 : 1, a.name) < (b.motion == e.motion ? 0 : 1, b.name) }
        if list.isEmpty { Text("Немає замін для обладнання вашого залу.").foregroundStyle(Color.quiet).plainRow() }
        ForEach(list) { x in
            NavigationLink { ExercisePage(e: x) } label: {
                HStack(spacing: 14) {
                    Portrait(e: x, size: 76)
                    VStack(alignment: .leading, spacing: 3) { Text(x.name).font(.headline); Text(x.gear + (x.motion == e.motion ? " · той самий рух" : "")).font(.subheadline).foregroundStyle(Color.quiet) }
                }
            }.listRowBackground(Color.base).listRowSeparatorTint(Color.line)
        }
    }
    func media() {
        player = nil; photo = nil
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        photo = UIImage(contentsOfFile: file.path)
        guard photo == nil else { return }
        let movie = URL.temporaryDirectory.appending(path: file.lastPathComponent + ".mov")
        do {
            try? FileManager.default.removeItem(at: movie)
            try FileManager.default.copyItem(at: file, to: movie)
            player = AVPlayer(url: movie); player?.isMuted = true
        } catch { self.error = "Не вдалося відкрити файл. " + error.localizedDescription }
    }
}
/// Тіло спереду й ззаду: підходи за період або навантаження однієї вправи.
struct BodyMap: View {
    var groups = [String: Int]()
    var work = [String: Int]()
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                ForEach([false, true], id: \.self) { back in
                    (work.isEmpty ? Anatomy(groups: groups, back: back) : Anatomy(work: work, back: back)).frame(maxWidth: .infinity).frame(height: 280)
                }
            }.padding(.vertical, 12).background(Color.stage, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            HStack { Text("Спереду").frame(maxWidth: .infinity); Text("Ззаду").frame(maxWidth: .infinity) }.font(.subheadline).foregroundStyle(Color.quiet)
            if work.isEmpty {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 3).fill(Color.muscle).frame(width: 16, height: 12); Text("не задіяно")
                    RoundedRectangle(cornerRadius: 3).fill(Color.strain.opacity(0.5)).frame(width: 16, height: 12); Text("менше")
                    RoundedRectangle(cornerRadius: 3).fill(Color.strain).frame(width: 16, height: 12); Text("більше підходів")
                }.font(.caption).foregroundStyle(Color.quiet)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Схема м’язів. " + (groups.isEmpty && work.isEmpty ? "Немає даних" : groups.merging(work, uniquingKeysWith: +).sorted { $0.value > $1.value }.map { $0.key }.joined(separator: ", ")))
    }
}

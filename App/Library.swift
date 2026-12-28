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
    @State private var custom = false
    @State private var picked = [Exercise]()

    var filtered: [Exercise] {
        s.catalog.filter { e in
            if let similar, similar.id == e.id || similar.muscle != e.muscle || !s.db.gear.contains(e.gear) { return false }
            return e.matches(search) && (muscle.isEmpty || e.muscle == muscle) && (gear.isEmpty || e.gear == gear) && (type.isEmpty || e.mode.label == type)
        }
    }
    var plain: Bool { search.isEmpty && muscle.isEmpty && gear.isEmpty && type.isEmpty && similar == nil }
    struct Group: Identifiable { let id: String; let items: [Exercise] }
    var groups: [Group] {
        let list = filtered.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        if let similar {
            let near = list.filter { $0.motion == similar.motion }, far = list.filter { $0.motion != similar.motion }
            return [Group(id: "Той самий рух", items: near), Group(id: "Та сама група м’язів", items: far)].filter { !$0.items.isEmpty }
        }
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
    var body: some View {
        let sections = groups
        ScrollViewReader { proxy in
            List {
                Section {
                    filters
                    Button("Створити власну вправу", systemImage: "plus") { custom = true }.frame(minHeight: 44)
                }.card()
                if sections.isEmpty {
                    Section { Text(similar == nil ? "Збігів немає. Змініть пошук або створіть власну вправу." : "Немає замін для обладнання вашого залу. Перевірте інвентар у профілі.").foregroundStyle(Color.quiet) }.card()
                }
                ForEach(sections) { g in
                    Section { ForEach(g.items) { e in cell(e) } } header: { Text(g.id).foregroundStyle(Color.quiet).id("section-" + g.id) }.card()
                }
            }
            .journal()
            .overlay(alignment: .trailing) { if plain { index(sections, proxy) } }
        }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Назва українською, EN, ES")
        .navigationTitle(similar == nil ? (choose == nil ? "Вправи" : "Вибір вправ") : "Заміни")
        .toolbar {
            if choose != nil {
                ToolbarItem(placement: .cancellationAction) { Button("Скасувати") { dismiss() } }
                if similar == nil { ToolbarItem(placement: .confirmationAction) { Button("Додати \(picked.count)") { choose?(picked); dismiss() }.disabled(picked.isEmpty) } }
            }
        }
        .sheet(isPresented: $custom) { Custom(name: search, motion: similar?.motion ?? "") { e in if choose != nil && similar == nil { picked.append(e) } } }
    }
    var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if similar == nil { filter("М’язи", $muscle, s.catalog.map(\.muscle)) }
                filter("Обладнання", $gear, s.catalog.map(\.gear))
                filter("Тип", $type, Mode.allCases.map(\.label))
                if !(muscle.isEmpty && gear.isEmpty && type.isEmpty) { Button("Скинути") { muscle = ""; gear = ""; type = "" }.buttonStyle(QuietButton(fill: false)) }
            }
        }
    }
    func filter(_ name: String, _ value: Binding<String>, _ list: [String]) -> some View {
        Menu {
            Picker(name, selection: value) { Text("Усі").tag(""); ForEach(Set(list).sorted(), id: \.self) { Text($0).tag($0) } }
        } label: {
            HStack(spacing: 6) { Text(value.wrappedValue.isEmpty ? name : value.wrappedValue); Image(systemName: "chevron.down").font(.caption.bold()) }
                .font(.subheadline.weight(.semibold)).padding(.horizontal, 12).frame(minHeight: 44)
                .background(value.wrappedValue.isEmpty ? Color.raised : Color.mintInk, in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(value.wrappedValue.isEmpty ? Color.words : Color.ink)
        }.accessibilityLabel(name + ", " + (value.wrappedValue.isEmpty ? "усі" : value.wrappedValue))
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
        return HStack(spacing: 12) {
            Pose(e: e).frame(width: 64, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.name).font(.headline).foregroundStyle(Color.words)
                if !e.en.isEmpty { Text(e.en).font(.subheadline).foregroundStyle(Color.quiet) }
                Text(e.muscle + (last.map { " · востаннє " + $0.result(e.mode) } ?? "")).font(.subheadline).foregroundStyle(Color.quiet).monospacedDigit()
            }
            Spacer(minLength: 0)
            if s.db.stars.contains(e.id) { Image(systemName: "star.fill").foregroundStyle(Color.record).accessibilityLabel("В обраних") }
            if let i = picked.firstIndex(where: { $0.id == e.id }) {
                Text("\(i + 1)").font(.headline).monospacedDigit().foregroundStyle(Color.ink).frame(width: 30, height: 30).background(Color.mintInk, in: Circle())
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
    @Environment(\.isPresented) private var presented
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
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(e.name).font(.title2.bold())
                    if !e.en.isEmpty { Text(e.en).foregroundStyle(Color.quiet) }
                    Text(e.gear + " · " + e.mode.label).font(.subheadline).foregroundStyle(Color.quiet)
                }
                Picker("Розділ", selection: $part) { Text("Техніка").tag(0); Text("Історія").tag(1); Text("Прогрес").tag(2); Text("Заміни").tag(3) }.pickerStyle(.segmented)
            }.card().listRowSeparator(.hidden)
            switch part {
            case 0: technique
            case 1: history
            case 2: ProgressSections(ex: e)
            default: swaps
            }
        }
        .journal()
        .navigationBarTitleDisplayMode(.inline)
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
        Section {
            Pose(e: e).frame(maxWidth: .infinity).frame(height: 170)
            HStack { Text("Початок").frame(maxWidth: .infinity); Text("Кінець").frame(maxWidth: .infinity) }.font(.subheadline).foregroundStyle(Color.quiet)
        }.card().listRowSeparator(.hidden)
        let g = e.guide
        if !g.steps.isEmpty {
            Section("Кроки") {
                ForEach(g.steps.indices, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: 12) { Text("\(i + 1)").font(.headline).foregroundStyle(Color.accentInk).monospacedDigit(); Text(g.steps[i]) }
                }
            }.card()
        }
        if !g.mistakes.isEmpty {
            Section("Типові помилки") { ForEach(g.mistakes, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").foregroundStyle(Color.words) } }.card()
        }
        Section("М’язи") {
            BodyMap(groups: [e.muscle: 1])
            LabeledContent("Основні", value: e.muscle)
            if !e.secondary.isEmpty { LabeledContent("Допоміжні", value: e.secondary) }
        }.card()
        Section("Моє фото або відео") {
            if let photo { Image(uiImage: photo).resizable().scaledToFit().accessibilityLabel("Власне фото вправи") }
            if let player { VideoPlayer(player: player).frame(height: 220) }
            PhotosPicker(photo == nil && player == nil ? "Додати фото або відео" : "Замінити файл", selection: $item, matching: .any(of: [.images, .videos])).frame(minHeight: 44)
            if photo != nil || player != nil { Button("Прибрати файл", role: .destructive) { try? FileManager.default.removeItem(at: file); photo = nil; player = nil } }
            if !error.isEmpty { Text(error).foregroundStyle(Color.record) }
        }.card()
        if s.db.custom.contains(where: { $0.id == e.id }) {
            Section { Button("Видалити власну вправу", role: .destructive) { remove = true } } footer: { Text("Записи в журналі й шаблонах залишаться.") }.card()
                .confirmationDialog("Видалити вправу з каталогу?", isPresented: $remove, titleVisibility: .visible) {
                    Button("Видалити", role: .destructive) { s.db.custom.removeAll { $0.id == e.id }; dismiss() }
                }
        }
    }
    @ViewBuilder var history: some View {
        let list = s.db.history.filter { $0.plan.blocks.contains { $0.ex.key == e.key } }.sorted { $0.start > $1.start }
        if list.isEmpty { Section { Text("Ця вправа ще не виконувалась. Після першого тренування тут з’являться всі підходи.").foregroundStyle(Color.quiet) }.card() }
        ForEach(list) { a in
            Section(a.stamp("d MMMM yyyy")) {
                NavigationLink { Detail(session: a) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(a.plan.blocks.filter { $0.ex.key == e.key }) { b in
                            ForEach(b.working) { r in Text(r.result(e.mode)) }
                        }
                    }.monospacedDigit()
                }
            }.card()
        }
    }
    @ViewBuilder var swaps: some View {
        let list = s.catalog.filter { $0.id != e.id && $0.muscle == e.muscle && s.db.gear.contains($0.gear) }.sorted { a, b in (a.motion == e.motion ? 0 : 1, a.name) < (b.motion == e.motion ? 0 : 1, b.name) }
        Section {
            if list.isEmpty { Text("Немає замін для обладнання вашого залу.").foregroundStyle(Color.quiet) }
            ForEach(list) { x in
                NavigationLink { ExercisePage(e: x) } label: {
                    VStack(alignment: .leading) { Text(x.name); Text(x.gear + (x.motion == e.motion ? " · той самий рух" : "")).font(.subheadline).foregroundStyle(Color.quiet) }
                }
            }
        }.card()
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
struct BodyMap: View {
    let groups: [String: Int]
    var body: some View {
        VStack(spacing: 6) {
            Canvas { c, s in
                let k = s.height / 200, top = max(1, groups.values.max() ?? 1)
                for back in [false, true] {
                    var g = c
                    g.translateBy(x: s.width * (back ? 0.72 : 0.28), y: 0); g.scaleBy(x: k, y: k)
                    func color(_ name: String) -> Color {
                        let n = groups[name] ?? 0
                        return n == 0 ? Color.quiet.opacity(0.28) : Color.accentInk.opacity(0.4 + 0.6 * Double(n) / Double(top))
                    }
                    func area(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ name: String, _ r: CGFloat = 6) {
                        g.fill(Path(roundedRect: CGRect(x: x - w / 2, y: y, width: w, height: h), cornerRadius: min(r, w / 2)), with: .color(color(name)))
                    }
                    area(0, 2, 20, 24, "", 10); area(0, 27, 10, 6, "")
                    if back {
                        area(0, 34, 30, 15, "Трапеції"); area(-10, 51, 18, 32, "Спина"); area(10, 51, 18, 32, "Спина")
                        area(-10, 85, 18, 18, "Сідниці", 9); area(10, 85, 18, 18, "Сідниці", 9)
                    } else {
                        area(-10, 36, 18, 20, "Груди"); area(10, 36, 18, 20, "Груди"); area(0, 58, 18, 36, "Прес", 4)
                        area(-14, 60, 7, 32, "Косі м’язи", 3); area(14, 60, 7, 32, "Косі м’язи", 3); area(0, 96, 34, 7, "", 3)
                    }
                    for i: CGFloat in [-1, 1] {
                        area(i * 26, 35, 12, 16, back ? "Задні дельти" : "Плечі"); area(i * 28, 53, 10, 24, back ? "Трицепс" : "Біцепс")
                        area(i * 31, 79, 9, 26, "Передпліччя", 4); area(i * 32, 107, 7, 10, "", 3)
                        if back { area(i * 10, 105, 17, 42, "Задня поверхня стегна"); area(i * 10, 150, 13, 34, "Литки") }
                        else { area(i * 12, 105, 14, 44, "Квадрицепси"); area(i * 3.5, 106, 5, 28, "Привідні м’язи", 2); area(i * 10, 152, 10, 32, "", 5) }
                        area(i * 11, 187, 13, 7, "", 3)
                    }
                }
            }.frame(height: 210)
            HStack { Text("Спереду").frame(maxWidth: .infinity); Text("Ззаду").frame(maxWidth: .infinity) }.font(.subheadline).foregroundStyle(Color.quiet)
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 3).fill(Color.quiet.opacity(0.28)).frame(width: 16, height: 12); Text("не задіяно")
                RoundedRectangle(cornerRadius: 3).fill(Color.accentInk.opacity(0.5)).frame(width: 16, height: 12); Text("менше")
                RoundedRectangle(cornerRadius: 3).fill(Color.accentInk).frame(width: 16, height: 12); Text("більше підходів")
            }.font(.caption).foregroundStyle(Color.quiet)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Схема м’язів. " + (groups.isEmpty ? "Немає даних" : groups.sorted { $0.value > $1.value }.map { $0.key }.joined(separator: ", ")))
    }
}

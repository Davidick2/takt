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
                    if similar == nil { muscles }
                    filters
                    Button("Створити власну вправу", systemImage: "plus") { custom = true }.font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentInk).frame(minHeight: 44)
                }.listRowBackground(Color.base).listRowSeparator(.hidden)
                if sections.isEmpty {
                    Section { Text(similar == nil ? "Збігів немає. Змініть пошук або створіть власну вправу." : "Немає замін для обладнання вашого залу. Перевірте інвентар у профілі.").foregroundStyle(Color.quiet) }.listRowBackground(Color.base)
                }
                ForEach(sections) { g in
                    Section { ForEach(g.items) { e in cell(e) } } header: { Text(g.id).font(.subheadline.bold()).foregroundStyle(Color.quiet).id("section-" + g.id) }
                        .listRowBackground(Color.base).listRowSeparator(.hidden).listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 22))
                }
            }
            .listStyle(.plain)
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
    static let order = ["Груди", "Спина", "Плечі", "Біцепс", "Трицепс", "Прес", "Квадрицепси", "Сідниці", "Задня поверхня стегна", "Литки", "Задні дельти", "Трапеції", "Передпліччя", "Косі м’язи", "Привідні м’язи", "Кардіо"]
    /// Вибір групи м’язів дотиком до фігури. Повторний дотик знімає вибір.
    var muscles: some View {
        let known = Set(s.catalog.map(\.muscle)), list = Self.order.filter(known.contains) + known.subtracting(Self.order).sorted()
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(list, id: \.self) { m in
                    let on = muscle == m
                    Button { muscle = on ? "" : m } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 20).fill(Color.stage)
                                if m == "Кардіо" { Image(systemName: "heart.fill").font(.largeTitle).foregroundStyle(Color.strain) }
                                else {
                                    Anatomy(groups: [m: 1], back: Anatomy.rear.contains(m)).frame(width: 130, height: 260).offset(y: (0.5 - Anatomy.center(m)) * 260)
                                }
                            }
                            .frame(width: 84, height: 84).clipShape(RoundedRectangle(cornerRadius: 20))
                            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(on ? Color.brand : Color.line, lineWidth: on ? 3 : 1))
                            .overlay(alignment: .topTrailing) { if on { Image(systemName: "checkmark").font(.caption.weight(.black)).foregroundStyle(Color.ink).frame(width: 24, height: 24).background(Color.brand, in: Circle()).padding(5) } }
                            Text(m).font(.caption.weight(on ? .heavy : .semibold)).foregroundStyle(Color.words).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).frame(width: 84)
                        }.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                    .buttonStyle(.plain).accessibilityLabel("М’язи: " + m).accessibilityAddTraits(on ? .isSelected : [])
                }
            }.padding(.vertical, 2)
        }
    }
    var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if similar == nil {
                    Button { mine.toggle() } label: { chip("Мій зал", mine, menu: false) }.buttonStyle(.plain).accessibilityAddTraits(mine ? .isSelected : []).accessibilityHint("Лише вправи з наявним обладнанням")
                }
                filter("Обладнання", $gear, s.catalog.map(\.gear))
                filter("Тип", $type, Mode.allCases.map(\.label))
                if !(muscle.isEmpty && gear.isEmpty && type.isEmpty && !mine) { Button("Скинути") { muscle = ""; gear = ""; type = ""; mine = false }.buttonStyle(QuietButton(fill: false)) }
            }
        }
    }
    func chip(_ text: String, _ on: Bool, menu: Bool) -> some View {
        HStack(spacing: 6) { Text(text); if menu { Image(systemName: "chevron.down").font(.caption.bold()) } }
            .font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(minHeight: 44)
            .background(on ? Color.brand : Color.raised, in: Capsule())
            .foregroundStyle(on ? Color.ink : Color.words)
    }
    func filter(_ name: String, _ value: Binding<String>, _ list: [String]) -> some View {
        Menu {
            Picker(name, selection: value) { Text("Усі").tag(""); ForEach(Set(list).sorted(), id: \.self) { Text($0).tag($0) } }
        } label: {
            chip(value.wrappedValue.isEmpty ? name : value.wrappedValue, !value.wrappedValue.isEmpty, menu: true)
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
        return HStack(spacing: 14) {
            Pose(e: e).padding(3).frame(width: 84, height: 84).background(Color.stage, in: RoundedRectangle(cornerRadius: 20)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.name).font(.headline).foregroundStyle(Color.words)
                if !e.en.isEmpty { Text(e.en).font(.subheadline).foregroundStyle(Color.quiet) }
                Text(last.map { "Востаннє " + $0.result(e.mode) } ?? e.muscle).font(.subheadline.weight(last == nil ? .regular : .semibold)).foregroundStyle(last == nil ? Color.quiet : Color.accentInk).monospacedDigit()
            }.multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if s.db.stars.contains(e.id) { Image(systemName: "star.fill").foregroundStyle(Color.record).accessibilityLabel("В обраних") }
            if let i = picked.firstIndex(where: { $0.id == e.id }) {
                Text("\(i + 1)").font(.headline).monospacedDigit().foregroundStyle(Color.ink).frame(width: 30, height: 30).background(Color.brand, in: Circle())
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
                Demo(e: e).listRowInsets(EdgeInsets()).listRowBackground(Color.white)
            }.listRowSeparator(.hidden)
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(e.name).font(.title.weight(.black)).fixedSize(horizontal: false, vertical: true)
                    if !e.en.isEmpty { Text(e.en).foregroundStyle(Color.quiet) }
                    Text(e.gear + " · " + e.mode.label).font(.subheadline).foregroundStyle(Color.quiet)
                }
                if let top = s.db.past(e).compactMap(\.best).max(by: { (number($0.kg) ?? 0, Int($0.reps) ?? 0) < (number($1.kg) ?? 0, Int($1.reps) ?? 0) }) {
                    HStack(spacing: 10) {
                        Image(systemName: "trophy.fill").font(.title3)
                        Text("Найкращий підхід " + top.result(e.mode)).font(.headline.weight(.heavy)).monospacedDigit()
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Color.ink).padding(14).background(LinearGradient.gold, in: RoundedRectangle(cornerRadius: 16)).accessibilityElement(children: .combine)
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
        let g = e.guide
        if !g.steps.isEmpty {
            Section("Кроки") {
                ForEach(g.steps.indices, id: \.self) { i in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i + 1)").font(.subheadline.weight(.heavy)).foregroundStyle(Color.ink).frame(width: 28, height: 28).background(Color.brand, in: Circle()).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        Text(g.steps[i]).padding(.top, 3)
                    }
                }
            }.card()
        }
        if !g.mistakes.isEmpty {
            Section("Типові помилки") { ForEach(g.mistakes, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").foregroundStyle(Color.words) } }.card()
        }
        Section("М’язи") {
            BodyMap(work: e.work)
            LabeledContent { Text(e.muscle) } label: { Label { Text("Основні") } icon: { Circle().fill(Tone(0xE0301C).color).frame(width: 12, height: 12) } }
            if !e.secondary.isEmpty { LabeledContent { Text(e.secondary) } label: { Label { Text("Допоміжні") } icon: { Circle().fill(Tone(0xF58A45).color).frame(width: 12, height: 12) } } }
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
                    HStack(spacing: 12) {
                        Portrait(e: x, size: 56)
                        VStack(alignment: .leading) { Text(x.name); Text(x.gear + (x.motion == e.motion ? " · той самий рух" : "")).font(.subheadline).foregroundStyle(Color.quiet) }
                    }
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
            }.padding(.vertical, 12).background(Color.stage, in: RoundedRectangle(cornerRadius: 20))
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

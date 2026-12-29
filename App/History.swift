import SwiftUI
import Charts
import TaktCore

struct History: View {
    @EnvironmentObject var s: Store
    @State private var remove: Session?
    @State private var copy: Plan?
    var body: some View {
        let items = s.db.history.sorted { $0.start > $1.start }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if items.isEmpty { empty }
                let months = Dictionary(grouping: items) { $0.stamp("yyyy-MM") }
                ForEach(months.keys.sorted(by: >), id: \.self) { key in
                    Text((months[key]?.first?.stamp("LLLL yyyy") ?? key).uppercased()).font(.subheadline.weight(.medium)).foregroundStyle(Color.quiet).padding(.top, 8).accessibilityAddTraits(.isHeader)
                    ForEach(months[key] ?? []) { a in Entry(a: a, copy: $copy, remove: $remove) }
                }
            }.padding(.horizontal, 16).padding(.bottom, 24)
        }
        .background(Color.base.ignoresSafeArea()).foregroundStyle(Color.words)
        .navigationTitle("Історія")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { NavigationLink("Прогрес") { Trends() } }
            ToolbarItem(placement: .topBarTrailing) { NavigationLink("Календар") { Months() } }
        }
        .sheet(item: $copy) { p in NavigationStack { Editor(plan: p) } }
        .confirmationDialog("Видалити тренування з журналу?", isPresented: Binding(get: { remove != nil }, set: { if !$0 { remove = nil } }), titleVisibility: .visible, presenting: remove) { a in
            Button("Видалити", role: .destructive) { s.db.history.removeAll { $0.id == a.id } }
        } message: { _ in Text("Рекорди й порівняння буде перераховано.") }
    }
    var empty: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Журнал порожній. Перше завершене тренування з’явиться тут.").foregroundStyle(Color.quiet)
            Button("Перейти до тренування") { s.tab = 0 }.buttonStyle(MainButton())
            Button("Імпортувати Strong") { s.importFile = true }.buttonStyle(QuietButton())
        }.outline()
    }
}
/// Картка тренування: тривалість, обсяг, рекорди й найкращий підхід кожної вправи.
struct Entry: View {
    @EnvironmentObject var s: Store
    let a: Session
    @Binding var copy: Plan?
    @Binding var remove: Session?
    var body: some View {
        NavigationLink { Detail(session: a) } label: { content.outline() }.buttonStyle(.plain)
            .overlay(alignment: .topTrailing) {
                Menu {
                    Button("Повторити це тренування", systemImage: "arrow.clockwise") { s.start(a.plan) }.disabled(s.db.active != nil)
                    Button("Копія в шаблони", systemImage: "square.on.square") { copy = a.plan.copy() }
                    Button("Видалити", systemImage: "trash", role: .destructive) { remove = a }
                } label: { Image(systemName: "ellipsis").chip() }.accessibilityLabel("Дії з тренуванням " + a.plan.title).padding(.top, 8).padding(.trailing, 12)
            }
    }
    var content: some View {
        let stars = s.book[a.id]?.count ?? 0
        return VStack(alignment: .leading, spacing: 8) {
            Text(a.plan.title).font(.headline).padding(.trailing, 56).multilineTextAlignment(.leading)
            Text(a.stamp("EEEE, d MMMM · HH:mm")).font(.subheadline).foregroundStyle(Color.quiet)
            Flow(spacing: 16) {
                Label(duration(a.elapsed(.now)), systemImage: "clock.fill")
                Label(grouped(a.volume) + " кг", systemImage: "scalemass.fill")
                if stars > 0 { Label("\(stars)", systemImage: "trophy.fill").accessibilityLabel("Рекордів \(stars)") }
            }.font(.subheadline).foregroundStyle(Color.quiet).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            VStack(spacing: 5) {
                HStack { Text("Вправа"); Spacer(minLength: 8); Text("Найкращий підхід") }.font(.subheadline.bold())
                ForEach(a.plan.blocks) { b in
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(b.rows.filter { $0.kind != "W" }.count) × " + b.ex.name).lineLimit(1).truncationMode(.tail)
                        Spacer(minLength: 10)
                        Text(b.best.map { best($0, b.ex.mode) } ?? "—").layoutPriority(1)
                    }.font(.subheadline).foregroundStyle(Color.quiet).monospacedDigit()
                }
            }.padding(.top, 2)
        }
    }
}
/// Обсяг останніх тижнів, серія та графіки.
struct Trends: View {
    @EnvironmentObject var s: Store
    var body: some View {
        List {
            if !s.db.history.isEmpty { Section { overview }.card() }
            ProgressSections(ex: nil)
        }.journal().navigationTitle("Прогрес").navigationBarTitleDisplayMode(.inline)
    }
    /// Обсяг за останні чотири тижні поруч із попередніми чотирма.
    var overview: some View {
        let start = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let weeks = (0..<8).map { i -> Double in
            let from = shifted(start, -7 * (7 - i)), to = shifted(from, 7)
            return s.db.history.filter { $0.start >= from && $0.start < to }.reduce(0) { $0 + $1.volume }
        }
        let now = weeks.suffix(4).reduce(0, +), before = weeks.prefix(4).reduce(0, +), top = max(1, weeks.max() ?? 1)
        let change = before > 0 ? Int(((now - before) / before * 100).rounded()) : nil
        return VStack(alignment: .leading, spacing: 8) {
            Text("Обсяг за 4 тижні").font(.subheadline).foregroundStyle(Color.quiet)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(grouped(now)).digits(30)
                Text("кг").font(.headline).foregroundStyle(Color.quiet)
                Spacer(minLength: 4)
                if let change { Label("\(abs(change)) %", systemImage: change < 0 ? "arrow.down.right" : "arrow.up.right").font(.headline).foregroundStyle(change < 0 ? Color.quiet : Color.gain).monospacedDigit() }
            }.lineLimit(1).minimumScaleFactor(0.6)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(weeks.indices, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 5).fill(i < 4 ? Color.quiet.opacity(0.35) : Color.plot).frame(maxWidth: .infinity).frame(height: max(4, 96 * weeks[i] / top))
                }
            }.frame(height: 96, alignment: .bottom).padding(.top, 4)
            HStack { Text("попередні 4").frame(maxWidth: .infinity); Text("останні 4").frame(maxWidth: .infinity) }.font(.caption).foregroundStyle(Color.quiet)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Обсяг за 4 тижні " + grouped(now) + " кг" + (change.map { ", " + signed(Double($0)) + " % до попередніх чотирьох" } ?? ""))
    }
}
/// Календар виконаних тренувань. Дотик до дня відкриває його записи.
struct Months: View {
    @EnvironmentObject var s: Store
    @State private var months = 6
    var body: some View {
        let marked = Dictionary(grouping: s.db.history) { $0.stamp("yyyy-MM-dd") }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                ForEach(0..<months, id: \.self) { i in month(i, marked) }
                Button("Показати попередні місяці") { months += 6 }.buttonStyle(QuietButton())
            }.padding(16)
        }
        .background(Color.base.ignoresSafeArea()).foregroundStyle(Color.words)
        .navigationTitle("Календар").navigationBarTitleDisplayMode(.inline)
    }
    func month(_ i: Int, _ marked: [String: [Session]]) -> some View {
        let d = calendar.date(byAdding: .month, value: -i, to: .now) ?? .now
        let start = calendar.dateInterval(of: .month, for: d)?.start ?? d
        let count = calendar.range(of: .day, in: .month, for: start)?.count ?? 30
        let offset = weekday(start) - 1
        return VStack(alignment: .leading, spacing: 8) {
            Text(label(start, "LLLL yyyy")).font(.headline).accessibilityAddTraits(.isHeader)
            HStack(spacing: 0) { ForEach(shortDays, id: \.self) { Text($0).font(.caption).foregroundStyle(Color.quiet).frame(maxWidth: .infinity) } }
            VStack(spacing: 2) {
                ForEach(0..<(offset + count + 6) / 7, id: \.self) { w in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { c in
                            let n = w * 7 + c - offset
                            if n >= 0 && n < count { cell(shifted(start, n), n + 1, marked) } else { Color.clear.frame(maxWidth: .infinity).frame(height: 44) }
                        }
                    }
                }
            }
        }
    }
    @ViewBuilder func cell(_ date: Date, _ n: Int, _ marked: [String: [Session]]) -> some View {
        if let list = marked[day(date)] {
            NavigationLink { DayLog(date: date, ids: list.map(\.id)) } label: { number(date, n, true) }.buttonStyle(.plain)
                .accessibilityLabel(label(date, "d MMMM") + ", " + list.map(\.plan.title).joined(separator: ", "))
        } else { number(date, n, false).accessibilityLabel(label(date, "d MMMM") + ", без тренування") }
    }
    func number(_ date: Date, _ n: Int, _ on: Bool) -> some View {
        Text("\(n)").font(.body.weight(on ? .bold : .regular)).monospacedDigit().dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .foregroundStyle(on ? Color.white : Color.words)
            .frame(width: 38, height: 38).background { if on { Circle().fill(Color.action) } }
            .overlay(Circle().stroke(calendar.isDateInToday(date) ? Color.accentInk : .clear, lineWidth: 2))
            .frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle())
    }
}
/// Усі тренування одного дня.
struct DayLog: View {
    @EnvironmentObject var s: Store
    let date: Date
    let ids: [UUID]
    @State private var copy: Plan?
    @State private var remove: Session?
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) { ForEach(s.db.history.filter { ids.contains($0.id) }.sorted { $0.start > $1.start }) { a in Entry(a: a, copy: $copy, remove: $remove) } }.padding(16)
        }
        .background(Color.base.ignoresSafeArea()).foregroundStyle(Color.words)
        .navigationTitle(label(date, "d MMMM yyyy")).navigationBarTitleDisplayMode(.inline)
        .sheet(item: $copy) { p in NavigationStack { Editor(plan: p) } }
        .confirmationDialog("Видалити тренування з журналу?", isPresented: Binding(get: { remove != nil }, set: { if !$0 { remove = nil } }), titleVisibility: .visible, presenting: remove) { a in
            Button("Видалити", role: .destructive) { s.db.history.removeAll { $0.id == a.id } }
        } message: { _ in Text("Рекорди й порівняння буде перераховано.") }
    }
}

struct Detail: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) private var dismiss
    let session: Session
    var summary = false
    @State private var remove = false
    @State private var edit: Plan?
    @State private var copy: Plan?
    var a: Session { s.db.history.first { $0.id == session.id } ?? session }
    var body: some View {
        let a = self.a, diff = s.db.compare(a), stars = s.book[a.id] ?? []
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    if summary { Label("Тренування записано", systemImage: "checkmark.circle.fill").font(.headline).foregroundStyle(Color.gain) }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(a.plan.title).font(.title.bold()).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        Text(a.stamp("EEEE, d MMMM yyyy · HH:mm")).font(.subheadline).foregroundStyle(Color.quiet)
                    }
                    Flow(spacing: 20) {
                        figure("Тривалість", duration(a.elapsed(.now)))
                        figure("Обсяг", grouped(a.volume) + " кг")
                        figure("Повторення", "\(a.plan.blocks.reduce(0) { $0 + $1.reps })")
                    }
                    if summary && !s.metrics.isEmpty { Label(s.metrics, systemImage: "heart") }
                    if !a.mood.isEmpty { Text("Самопочуття: " + a.mood) }
                    if !a.note.isEmpty { Text("Наступного разу: " + a.note) }
                }
            }.listRowBackground(Color.base).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            Section {
                if diff.matched > 0 {
                    Text(signed(diff.volume) + " кг · " + signed(Double(diff.reps)) + " повт.").font(.title2.bold()).monospacedDigit().foregroundStyle(diff.volume > 0 || diff.reps > 0 ? Color.gain : Color.words).accessibilityIdentifier("delta")
                    Text(diff.matched == diff.changes.count ? "Порівняно з попереднім виконанням кожної вправи." : "Порівняно \(diff.matched) із \(diff.changes.count) вправ. Решта виконана вперше.").font(.subheadline).foregroundStyle(Color.quiet)
                } else { Text("Перше виконання цих вправ. Воно стане базою для порівняння.").foregroundStyle(Color.quiet) }
                DisclosureGroup("Як рахується обсяг") {
                    Text("Кілограми × повторення в робочих підходах. Для пари гантелей множимо на два, для окремих сторін додаємо обидві. Розминка, кардіо та власна вага до обсягу не входять, додаткова вага входить. Показники тренажерів не прирівнюються до штанги. Найкращий підхід той, де більша вага, а за рівної ваги більше повторень.").font(.subheadline)
                }
            } header: { Text("Зміна з минулого разу") }.card()
            if !stars.isEmpty {
                Section("Відзнаки") {
                    ForEach(stars) { r in
                        HStack(spacing: 12) {
                            Image(systemName: "trophy.fill").foregroundStyle(Color.record).frame(width: 32)
                            VStack(alignment: .leading) { Text(r.name); Text(r.title).font(.subheadline).foregroundStyle(Color.quiet) }
                            Spacer()
                            Text(r.value).font(.headline).monospacedDigit().foregroundStyle(Color.record)
                        }.accessibilityElement(children: .combine)
                    }
                }.card()
            }
            ForEach(a.plan.blocks) { b in block(b, diff.changes.first { $0.id == b.id }) }
            Section {
                Button("Повторити це тренування", systemImage: "arrow.clockwise") {
                    let plan = a.plan
                    dismiss()
                    Task { try? await Task.sleep(for: .milliseconds(500)); s.start(plan) }
                }.disabled(s.db.active != nil)
                Button("Копія в шаблони", systemImage: "square.on.square") { copy = a.plan.copy() }
                Button("Виправити", systemImage: "pencil") { edit = a.plan }
                Button("Видалити", systemImage: "trash", role: .destructive) { remove = true }
            }.card()
        }
        .journal()
        .navigationTitle(summary ? "Підсумок" : "Тренування").navigationBarTitleDisplayMode(.inline)
        .toolbar { if summary { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } } }
        .confirmationDialog("Видалити тренування з журналу?", isPresented: $remove, titleVisibility: .visible) {
            Button("Видалити", role: .destructive) { dismiss(); s.db.history.removeAll { $0.id == session.id } }
        } message: { Text("Рекорди й порівняння буде перераховано.") }
        .sheet(item: $copy) { p in NavigationStack { Editor(plan: p) } }
        .sheet(item: $edit) { p in Fix(plan: p, id: a.id) }
    }
    func figure(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) { Text(value).font(.title3.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6); Text(name).font(.subheadline).foregroundStyle(Color.quiet) }.accessibilityElement(children: .combine)
    }
    func block(_ b: Block, _ c: Change?) -> some View {
        Section {
            if !b.note.isEmpty { Label(b.note, systemImage: "pin").font(.subheadline) }
            ForEach(b.rows) { r in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(r.kind == "S" ? "\(b.rows.prefix { $0.id != r.id }.filter { $0.kind != "W" }.count + 1)" : r.kind).font(.headline).foregroundStyle(r.kind == "S" ? Color.quiet : Color.record).frame(minWidth: 20)
                    VStack(alignment: .leading) {
                        Text(best(r, b.ex.mode))
                        if b.ex.mode == .cardio && !(r.speed + r.grade).isEmpty { Text([r.speed.isEmpty ? "" : r.speed + " км/год", r.grade.isEmpty ? "" : "нахил " + r.grade + " %"].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).foregroundStyle(Color.quiet) }
                        if !(r.effort + r.note).isEmpty { Text([r.effort, r.note].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).foregroundStyle(Color.quiet) }
                    }
                }.monospacedDigit()
            }
            if let c, let before = c.before {
                Text("Минулого разу " + before.working.map { $0.result(b.ex.mode) }.joined(separator: ", ")).font(.subheadline).foregroundStyle(Color.quiet).monospacedDigit()
            }
            if s.db.tips { advice(b) }
        } header: {
            HStack(spacing: 10) { Portrait(e: b.ex, size: 52); Text(b.ex.name).font(.headline).foregroundStyle(Color.words).textCase(nil) }
        } footer: {
            if let c, c.before != nil { Text(signed(c.volume) + " кг · " + signed(Double(c.reps)) + " повт.").monospacedDigit() }
        }.card()
    }
    @ViewBuilder func advice(_ b: Block) -> some View {
        if let next = b.suggestion(step: s.db.step(b.ex), weights: s.db.available(b.ex)) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Спробуйте " + next.map { $0.result(b.ex.mode) }.joined(separator: ", ")).font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentInk).monospacedDigit()
                Text(number(next.first?.kg ?? "") == number(b.working.first?.kg ?? "") ? "Техніка й запас дозволяють додати одне повторення сумарно." : "Усі підходи на верхній межі із запасом 1–2 повторення, тому можна взяти наступну вагу.").font(.subheadline).foregroundStyle(Color.quiet)
            }
        }
    }
}
struct Fix: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) private var dismiss
    @State var plan: Plan
    let id: UUID
    var body: some View {
        NavigationStack {
            List {
                Section { TextField("Назва", text: $plan.title) }.card()
                Section { ForEach($plan.blocks) { $b in NavigationLink { BlockEdit(b: $b) } label: { Outline(b: b) } }.onDelete { plan.blocks.remove(atOffsets: $0) } }.card()
            }
            .journal()
            .navigationTitle("Виправлення").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Скасувати") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Зберегти") {
                        for i in plan.blocks.indices { for j in plan.blocks[i].rows.indices { plan.blocks[i].rows[j].done = true } }
                        plan.blocks.removeAll { $0.rows.isEmpty }
                        if let k = s.db.history.firstIndex(where: { $0.id == id }) { s.db.history[k].plan = plan }
                        dismiss()
                    }.disabled(plan.blocks.flatMap(\.rows).isEmpty || !plan.blocks.allSatisfy { b in b.rows.allSatisfy { $0.valid(b.ex.mode) } })
                }
            }
        }
    }
}

struct Sample: Identifiable {
    let source: Session, value: Double
    var id: UUID { source.id }
}
/// Секції прогресу для всієї історії або однієї вправи.
struct ProgressSections: View {
    @EnvironmentObject var s: Store
    let ex: Exercise?
    @State private var days = 84
    @State private var metric = "Обсяг"
    @State private var selection: Date?
    @State private var bar: String?
    var list: [Session] {
        let from = days == 0 ? Date.distantPast : shifted(.now, -days)
        return s.db.history.filter { a in a.start >= from && (ex == nil || a.plan.blocks.contains { $0.ex.key == ex?.key }) }.sorted { $0.start < $1.start }
    }
    func blocks(_ a: Session) -> [Block] { a.plan.blocks.filter { (ex == nil || $0.ex.key == ex?.key) && $0.ex.mode != .time && $0.ex.mode != .cardio } }
    var metrics: [String] {
        var m = ["Обсяг", "Повторення", "Підходи", "Частота"]
        if let ex, ![Mode.body, .time, .cardio].contains(ex.mode) {
            m.insert("Вага", at: 0)
            if ex.mode == .load && ex.gear == "Штанга" { m.append("1ПМ") }
        }
        return m
    }
    func points(_ list: [Session]) -> [Sample] {
        let weeks = Dictionary(grouping: list) { calendar.dateInterval(of: .weekOfYear, for: $0.start)?.start ?? $0.start }
        if metric == "Частота" { return weeks.values.compactMap { w in w.min { $0.start < $1.start }.map { Sample(source: $0, value: Double(w.count)) } }.sorted { $0.source.start < $1.source.start } }
        return list.compactMap { a in
            let bs = blocks(a)
            guard !bs.isEmpty else { return nil }
            let value: Double?
            switch metric {
            case "Вага": value = bs.compactMap { b in b.working.compactMap { r in [number(r.kg), b.ex.mode == .sides ? number(r.rightKG) : nil].compactMap { $0 }.max() }.max() }.max()
            case "Повторення": value = Double(bs.reduce(0) { $0 + $1.reps })
            case "Підходи": value = Double(bs.reduce(0) { $0 + $1.working.count })
            case "1ПМ": value = bs.flatMap(\.working).compactMap(\.estimate).max()
            default: value = bs.reduce(0) { $0 + $1.volume }
            }
            return value.map { Sample(source: a, value: $0) }
        }
    }
    var unit: String { ["Обсяг": "кг за заняття", "Вага": "кг, найбільша за заняття", "Повторення": "за заняття", "Підходи": "робочих за заняття", "Частота": "тренувань за тиждень", "1ПМ": "кг, приблизна оцінка"][metric] ?? "" }
    var body: some View {
        let list = self.list, points = self.points(list)
        Section {
            Picker("Період", selection: $days) { Text("4 тижні").tag(28); Text("12 тижнів").tag(84); Text("Рік").tag(365); Text("Усе").tag(0) }.pickerStyle(.segmented)
            Picker("Показник", selection: $metric) { ForEach(metrics, id: \.self) { Text($0).tag($0) } }
            if points.isEmpty {
                Text(s.db.history.isEmpty ? "Графік з’явиться після першого тренування." : "За цей період даних немає.").foregroundStyle(Color.quiet)
                if s.db.history.isEmpty { Button("Перейти до тренування") { s.tab = 0 }.buttonStyle(MainButton()) }
            } else {
                headline(points)
                if bars(points) { columns(points) } else { chart(points) }
                if let p = chosen(points) {
                    NavigationLink { Detail(session: p.source) } label: { Text("Відкрити тренування " + p.source.stamp("d MMMM")).font(.subheadline.weight(.semibold)) }
                } else { Text("Торкніться графіка, щоб відкрити тренування.").font(.subheadline).foregroundStyle(Color.quiet) }
            }
            if metric == "1ПМ" { Text("Оцінка одноповторного максимуму за формулою Еплі: кг × (1 + повтори / 30) для 2–10 повторень. Для одного повторення береться фактична вага. Це приблизне число, а не результат.").font(.subheadline).foregroundStyle(Color.quiet) }
        }.card().listRowSeparator(.hidden)
        if ex == nil {
            let groups = Dictionary(grouping: list.flatMap { blocks($0) }) { $0.ex.muscle }.mapValues { $0.reduce(0) { $0 + $1.working.count } }.filter { $0.value > 0 }
            Section {
                BodyMap(groups: groups)
                ForEach(groups.sorted { ($0.value, $1.key) > ($1.value, $0.key) }, id: \.key) { g in
                    VStack(spacing: 6) {
                        HStack { Text(g.key); Spacer(); Text(sets(g.value)).font(.subheadline.weight(.semibold)).monospacedDigit() }
                        Track(value: Double(g.value) / Double(max(1, groups.values.max() ?? 1)), style: Color.strain)
                    }.padding(.vertical, 2).accessibilityElement(children: .combine)
                }
            } header: { Text("Робочі підходи за основними м’язами") } footer: { Text("Підхід зараховується лише основній групі вправи. Допоміжні м’язи не додаються.") }.card()
        }
    }
    /// Вага й оцінка максимуму показані лінією, накопичені величини стовпчиками.
    func bars(_ points: [Sample]) -> Bool { !["Вага", "1ПМ"].contains(metric) && points.count <= 40 }
    func chosen(_ points: [Sample]) -> Sample? {
        if bars(points) { return bar.flatMap { id in points.first { $0.id.uuidString == id } } }
        guard let d = selection else { return nil }
        return points.min { abs($0.source.start.timeIntervalSince(d)) < abs($1.source.start.timeIntervalSince(d)) }
    }
    /// Вибране або останнє значення великим числом і зміна від початку періоду.
    @ViewBuilder func headline(_ points: [Sample]) -> some View {
        if let p = chosen(points) ?? points.last, let first = points.first {
            let change = ((p.value - first.value) * 10).rounded() / 10
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(p.value >= 1000 ? grouped(p.value) : ua((p.value * 10).rounded() / 10)).digits(34)
                    Spacer(minLength: 4)
                    if p.id != first.id { Text(signed(change)).font(.headline).monospacedDigit().foregroundStyle(change > 0 ? Color.gain : Color.quiet).accessibilityLabel("Зміна від початку періоду " + signed(change)) }
                }.lineLimit(1).minimumScaleFactor(0.6)
                Text(unit + " · " + p.source.stamp("d MMMM yyyy")).font(.subheadline).foregroundStyle(Color.quiet)
            }
        }
    }
    func columns(_ points: [Sample]) -> some View {
        let active = chosen(points), every = max(1, (points.count + 3) / 4)
        let marks = points.indices.filter { $0 % every == 0 }.map { points[$0].id.uuidString }
        return Chart {
            ForEach(points) { p in
                BarMark(x: .value("Тренування", p.id.uuidString), y: .value(metric, p.value), width: .ratio(0.72))
                    .foregroundStyle(Color.plot).opacity(active == nil || active?.id == p.id ? 1 : 0.35).cornerRadius(4)
                    .accessibilityLabel(p.source.stamp("d MMMM yyyy")).accessibilityValue(ua((p.value * 10).rounded() / 10))
            }
        }
        .chartXSelection(value: $bar)
        .chartXAxis { AxisMarks(values: marks) { v in AxisValueLabel { if let id = v.as(String.self), let p = points.first(where: { $0.id.uuidString == id }) { Text(p.source.stamp("d.MM")) } } } }
        .frame(height: 220)
    }
    func chart(_ points: [Sample]) -> some View {
        let active = chosen(points), top = points.map(\.value).max() ?? 0, least = points.map(\.value).min() ?? 0
        let zero = !["Вага", "1ПМ"].contains(metric), floor = zero ? 0 : max(0, least - max(2.5, (top - least) * 0.25))
        return Chart {
            if points.count > 1 { RuleMark(y: .value("Найбільше", top)).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4])).foregroundStyle(Color.record) }
            ForEach(points) { p in
                if points.count > 1 {
                    AreaMark(x: .value("Дата", p.source.start), yStart: .value("Низ", floor), yEnd: .value(metric, p.value)).foregroundStyle(LinearGradient(colors: [Color.plot.opacity(0.4), Color.plot.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("Дата", p.source.start), y: .value(metric, p.value)).foregroundStyle(Color.plot).lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
                PointMark(x: .value("Дата", p.source.start), y: .value(metric, p.value)).foregroundStyle(p.value == top ? Color.record : Color.plot).symbolSize(active?.id == p.id ? 160 : 60)
            }
        }
        .chartYScale(domain: floor...max(floor + 1, top + (top - floor) * 0.12))
        .chartXSelection(value: $selection)
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { v in AxisGridLine(); AxisValueLabel { if let d = v.as(Date.self) { Text(label(d, "d.MM")) } } } }
        .frame(height: 220)
    }
}

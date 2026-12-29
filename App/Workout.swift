import SwiftUI
import TaktCore

struct Workout: View {
    @EnvironmentObject var s: Store
    @EnvironmentObject var music: Spotify
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var finish = false
    @State private var player = false
    @State private var order = false
    @State private var adding = false
    @State private var disks = false
    @State private var replacing: Block?
    @State private var technique: Exercise?
    @State private var source: Block?
    @State private var picked: Exercise?
    @State private var alternative: Exercise?
    @State private var editing: Row?
    @State private var warm: Block?
    @State private var invalid: UUID?
    @State private var lastTap = Date.distantPast
    @FocusState private var field: String?
    var hue: Hue { s.db.active.map { Hue.of($0.original) } ?? Hue.all[1] }

    var body: some View {
        NavigationStack {
            Group {
                if let a = s.db.active { content(a) } else { Color.base }
            }
            .background(Color.base.ignoresSafeArea())
            .foregroundStyle(Color.words)
            .toolbar(.hidden, for: .navigationBar)
        }
        .tint(.accentInk)
    }

    // MARK: Каркас
    func content(_ a: Session) -> some View {
        VStack(spacing: 0) {
            header(a)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 32) {
                        if !s.db.focus { Text(a.plan.title).poster(34).accessibilityAddTraits(.isHeader) }
                        ForEach(a.plan.blocks) { b in
                            if let i = a.plan.blocks.firstIndex(where: { $0.id == b.id }), !s.db.focus || i == a.index {
                                exercise(a, i).id(b.id)
                            }
                        }
                        if a.plan.blocks.isEmpty { Text("Додайте першу вправу.").foregroundStyle(Color.quiet) }
                        Flow {
                            Button("Додати вправи", systemImage: "plus") { adding = true }
                            Button("Диски", systemImage: "circle.circle") { disks = true }
                        }.buttonStyle(QuietButton())
                    }
                    .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: a.index) { _, _ in if let id = a.current?.id { move(still) { proxy.scrollTo(id, anchor: .top) } } }
                .onChange(of: a.current.flatMap { b in a.next.map { b.rows[$0].id } }) { _, row in
                    guard let row else { return }
                    // Після зміни нижньої панелі поточний підхід має лишатися на видноті.
                    Task {
                        try? await Task.sleep(for: .milliseconds(400))
                        if field == nil { move(still) { proxy.scrollTo(row.uuidString) } }
                    }
                }
                .onChange(of: field) { _, value in
                    guard let value else { return }
                    Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        move(still) { proxy.scrollTo(String(value.dropLast()), anchor: .center) }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { if field == nil { bottom(a) } }
        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { n in
            guard let f = n.object as? UITextField else { return }
            DispatchQueue.main.async { f.selectAll(nil) }
        }
        .toolbar { ToolbarItemGroup(placement: .keyboard) { keys } }
        .sheet(isPresented: $finish) { Ending(finish: $finish) }
        .sheet(isPresented: $order) { Order(open: $order) }
        .sheet(isPresented: $adding) {
            NavigationStack { Library { items in s.change { $0.plan.blocks += items.map { Block($0, [starter($0), starter($0), starter($0)]) }; $0.advance() } } }
        }
        .sheet(isPresented: $disks) { NavigationStack { Plates(target: a.current.flatMap { b in a.next.map { b.rows[$0].kg } } ?? "") } }
        .sheet(isPresented: $player) { NavigationStack { Music().toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { player = false } } } } }
        .sheet(item: $replacing, onDismiss: { alternative = picked; picked = nil }) { b in
            NavigationStack { Library(similar: b.ex) { list in source = b; picked = list.first } }
        }
        .sheet(item: $technique) { e in
            NavigationStack { ExercisePage(e: e).toolbar { ToolbarItem(placement: .cancellationAction) { Button { technique = nil } label: { Image(systemName: "xmark") }.accessibilityLabel("Закрити") } } }
        }
        .sheet(item: $warm) { b in Warmup(b: b) }
        .sheet(item: $editing) { r in editor(a, r) }
        .confirmationDialog(alternative.map { "Замінити на «\($0.name)»?" } ?? "", isPresented: Binding(get: { alternative != nil }, set: { if !$0 { alternative = nil } }), titleVisibility: .visible) {
            Button("Тільки сьогодні") { replace(false) }
            if s.db.plans.contains(where: { $0.id == a.original.id }) { Button("Змінити й у шаблоні") { replace(true) } }
            Button("Скасувати", role: .cancel) { alternative = nil }
        } message: { Text("Виконані підходи залишаться за попередньою вправою.") }
    }
    func move(_ still: Bool, _ action: () -> Void) { if still { action() } else { withAnimation(.easeOut(duration: 0.2), action) } }

    @ViewBuilder var keys: some View {
        Button { bump(-1) } label: { Image(systemName: "minus") }.accessibilityLabel("Менше на крок")
        Button { bump(1) } label: { Image(systemName: "plus") }.accessibilityLabel("Більше на крок")
        Spacer()
        Button("Далі") { forward() }
        Button("Готово") { hide() }.bold()
    }
    func hide() {
        field = nil
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    // MARK: Верх
    func header(_ a: Session) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Button { s.show = false } label: { Image(systemName: "chevron.down").frame(width: 44, height: 44) }.accessibilityLabel("Згорнути")
                TimelineView(.periodic(from: .now, by: 1)) { t in
                    Text(clock(a.elapsed(t.date))).digits(30).lineLimit(1).minimumScaleFactor(0.6).accessibilityLabel("Тривалість " + clock(a.elapsed(t.date)))
                }
                Button { s.change { $0.toggle(.now) } } label: { Image(systemName: a.pause == nil ? "pause.fill" : "play.fill").frame(width: 44, height: 44) }
                    .accessibilityLabel(a.pause == nil ? "Пауза тренування" : "Продовжити тренування")
                Spacer(minLength: 0)
                if a.volume > 0 && !size.isAccessibilitySize {
                    Text(grouped(a.volume) + " кг").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Color.quiet).lineLimit(1).minimumScaleFactor(0.7).padding(.trailing, 6)
                        .accessibilityLabel("Обсяг " + grouped(a.volume) + " кг")
                }
                Button { hide(); finish = true } label: {
                    Text("Завершити").chip()
                }.fixedSize()
            }
            if !size.isAccessibilitySize && !a.plan.blocks.isEmpty { strip(a) }
            HStack(spacing: 0) {
                counter(a)
                Spacer()
                Button(s.db.focus ? "Усі вправи" : "Фокус") { s.db.focus.toggle() }.font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentInk).frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 16)
        .background(Color.base)
    }
    func closed(_ b: Block) -> Double { b.rows.isEmpty ? 1 : Double(b.rows.filter { !$0.open }.count) / Double(b.rows.count) }
    func counter(_ a: Session) -> some View {
        Button { order = true } label: {
            Text("Вправа \(min(a.index + 1, a.plan.blocks.count)) із \(a.plan.blocks.count)").font(.subheadline.weight(.semibold)).monospacedDigit()
                .frame(minHeight: 44).padding(.horizontal, 4)
        }.accessibilityHint("Відкриває порядок вправ")
    }
    /// Стрічка вправ тренування. Кільце показує виконані підходи, дотик відкриває вправу.
    func strip(_ a: Session) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(a.plan.blocks) { b in
                        let on = b.id == a.current?.id, part = closed(b)
                        Button { hide(); s.change { t in t.index = t.plan.blocks.firstIndex { $0.id == b.id } ?? 0 } } label: {
                            Pose(e: b.ex).padding(7).frame(width: 54, height: 54)
                                .background { if on { Circle().fill(hue.fill) } else { Circle().fill(Color.panel) } }
                                .overlay(Circle().inset(by: 1.5).stroke(on ? Color.words : Color.line, lineWidth: 3))
                                .overlay(Circle().inset(by: 1.5).trim(from: 0, to: part).stroke(Color.tick, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)))
                                .overlay(alignment: .bottomTrailing) { if part >= 1 { Image(systemName: "checkmark").font(.system(size: 9, weight: .black)).foregroundStyle(Color.ink).frame(width: 18, height: 18).background(Color.tick, in: Circle()) } }
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain).id(b.id)
                        .accessibilityElement(children: .ignore).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                        .accessibilityLabel(b.ex.name + ", закрито \(b.rows.filter { !$0.open }.count) із \(b.rows.count)")
                    }
                }.padding(.horizontal, 16).padding(.vertical, 2)
            }
            .padding(.horizontal, -16)
            .onAppear { if let id = a.current?.id { proxy.scrollTo(id, anchor: .center) } }
            .onChange(of: a.index) { _, _ in if let id = a.current?.id { move(still) { proxy.scrollTo(id, anchor: .center) } } }
        }
    }

    // MARK: Вправа
    func exercise(_ a: Session, _ i: Int) -> some View {
        let b = a.plan.blocks[i], past = s.db.past(b.ex).first
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title(a, i)).poster(26).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text(b.ex.gear + " · " + b.ex.mode.label).font(.subheadline).foregroundStyle(Color.quiet)
                    if !b.note.isEmpty { Label(b.note, systemImage: "pin.fill").font(.subheadline).foregroundStyle(Color.quiet) }
                }
                Spacer(minLength: 0)
                HStack(spacing: 2) {
                    Button { technique = b.ex } label: { Image(systemName: "chart.xyaxis.line") }.buttonStyle(ChipButton()).accessibilityLabel("Техніка й історія")
                    more(a, b, i)
                }
            }
            goal(a, b, past)
            table(b, i, past)
            Button {
                s.change { a in
                    guard let k = a.plan.blocks.firstIndex(where: { $0.id == b.id }) else { return }
                    a.plan.blocks[k].rows.append(b.rows.last(where: { $0.kind != "W" })?.fresh() ?? starter(b.ex))
                }
            } label: { Label("Ще підхід", systemImage: "plus") }.buttonStyle(QuietButton())
        }
    }
    func title(_ a: Session, _ i: Int) -> String {
        let b = a.plan.blocks[i]
        guard !b.group.isEmpty else { return b.ex.name }
        return b.group + "\(a.plan.blocks.prefix(i + 1).filter { $0.group == b.group }.count) · " + b.ex.name
    }
    func more(_ a: Session, _ b: Block, _ i: Int) -> some View {
        Menu {
            Button("Замінити вправу", systemImage: "arrow.triangle.2.circlepath") { hide(); replacing = b }
            Button("Відкласти на потім", systemImage: "arrow.down.to.line") { hide(); s.change { $0.postpone(i) } }.disabled(i + 1 >= a.plan.blocks.count)
            Button("Розминка перед вправою", systemImage: "flame") { warm = b }.disabled([Mode.body, .time, .cardio].contains(b.ex.mode))
            if b.group.isEmpty || a.plan.blocks.indices.contains(i + 1) && a.plan.blocks[i + 1].group != b.group {
                Button("Суперсет із наступною", systemImage: "link") { s.change { $0.link(i) } }.disabled(i + 1 >= a.plan.blocks.count)
            }
            if !b.group.isEmpty { Button("Прибрати із суперсету") { s.change { $0.plan.blocks[i].group = "" } } }
            Button("Пропустити вправу", systemImage: "forward.end") {
                s.change { a in
                    for j in a.plan.blocks[i].rows.indices where a.plan.blocks[i].rows[j].open { a.plan.blocks[i].rows[j].skip = true }
                    a.advance()
                }
            }
        } label: { Image(systemName: "ellipsis").chip() }
            .accessibilityLabel("Дії з вправою")
    }
    /// Минулий результат і ціль активного підходу великим текстом.
    @ViewBuilder func goal(_ a: Session, _ b: Block, _ past: Block?) -> some View {
        if let j = b.rows.firstIndex(where: \.open) {
            let r = b.rows[j], old = b.previous(j, in: past), n = b.rows.prefix(j).filter { $0.kind != "W" }.count
            let advice = s.db.tips && r.kind != "W" ? past?.suggestion(step: s.db.step(b.ex), weights: s.db.available(b.ex)) : nil
            let proposed = advice.flatMap { $0.indices.contains(n) ? $0[n] : nil }
            let same = number(proposed?.kg ?? "") == number(r.kg)
            let base = template(a, b, r, n), aim = same ? proposed ?? base : base
            let before = "Минулого разу " + (old?.result(b.ex.mode) ?? "—")
            let range = [Mode.time, .cardio].contains(b.ex.mode) || r.kind == "W" ? "" : solid("Діапазон \(r.low)–\(r.high)") + " · " + solid("відпочинок " + clock(r.rest))
            let disks = b.ex.gear == "Штанга" && b.ex.mode == .load ? Barbell.side(aim.kg, s.db) : nil
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 4) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(r.kind == "W" ? "Розминка" : "Ціль · підхід \(n + 1) із \(b.rows.filter { $0.kind != "W" }.count)").font(.subheadline.weight(.semibold)).opacity(0.9)
                        big(aim, b.ex.mode)
                        Text(before).font(.subheadline.weight(.medium))
                        if !range.isEmpty { Text(range).font(.footnote).fixedSize(horizontal: false, vertical: true) }
                    }
                    .layoutPriority(1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(["Ціль " + aim.result(b.ex.mode), before, range].filter { !$0.isEmpty }.joined(separator: ". "))
                    Spacer(minLength: 0)
                    if !size.isAccessibilitySize {
                        Button { technique = b.ex } label: {
                            Pose(e: b.ex).frame(width: 118, height: 118).lit()
                                .overlay(alignment: .bottomTrailing) { Image(systemName: "play.fill").font(.caption).foregroundStyle(hue.color).frame(width: 30, height: 30).background(.white, in: Circle()) }
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel("Техніка вправи")
                    }
                }
                if let disks {
                    Button { self.disks = true } label: {
                        HStack(spacing: 10) {
                            if !size.isAccessibilitySize { Barbell(side: disks, metal: .white).frame(width: 96, height: 40).padding(.horizontal, 6).padding(.vertical, 3).background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 10, style: .continuous)) }
                            Text(disks.isEmpty ? "Лише гриф" : disks.map(ua).joined(separator: " + ") + " на бік")
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.caption.bold())
                        }
                    }.buttonStyle(.plain).font(.subheadline.weight(.semibold)).frame(minHeight: 44).accessibilityLabel("Диски на один бік: " + (disks.isEmpty ? "лише гриф" : disks.map(ua).joined(separator: " + ")))
                }
                if let proposed, !same {
                    Button { accept(b, advice ?? []) } label: { Label("Спробувати " + proposed.result(b.ex.mode), systemImage: "arrow.up.right") }.buttonStyle(MainButton(fill: .white))
                    Text("Минулого разу всі підходи були на верхній межі із запасом.").font(.subheadline)
                }
            }
            .monospacedDigit().flood(hue, 16)
        }
    }
    @ViewBuilder func big(_ r: Row, _ m: Mode) -> some View {
        if [Mode.load, .pair, .extra].contains(m), !r.kg.isEmpty, !r.reps.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text((m == .extra ? "+" : "") + r.kg.replacingOccurrences(of: ".", with: ",")).digits(62)
                Text("кг ×").poster(20).fixedSize()
                Text(r.reps).digits(62)
            }.lineLimit(1).minimumScaleFactor(0.4)
        } else {
            Text(r.result(m)).digits(50).lineLimit(1).minimumScaleFactor(0.35)
        }
    }
    func template(_ a: Session, _ b: Block, _ r: Row, _ n: Int) -> Row {
        let rows = a.original.blocks.first { $0.id == b.id && $0.ex.key == b.ex.key }?.rows.filter { $0.kind != "W" } ?? []
        return r.kind == "W" || !rows.indices.contains(n) ? r : rows[n]
    }
    func accept(_ b: Block, _ advice: [Row]) {
        s.change { a in
            guard let i = a.plan.blocks.firstIndex(where: { $0.id == b.id }) else { return }
            var n = 0
            for j in a.plan.blocks[i].rows.indices where a.plan.blocks[i].rows[j].kind != "W" {
                if a.plan.blocks[i].rows[j].open, advice.indices.contains(n) {
                    a.plan.blocks[i].rows[j].kg = advice[n].kg; a.plan.blocks[i].rows[j].reps = advice[n].reps
                }
                n += 1
            }
        }
    }

    // MARK: Таблиця підходів
    func table(_ b: Block, _ i: Int, _ past: Block?) -> some View {
        let m = b.ex.mode, wide = !size.isAccessibilitySize && ![Mode.cardio, .time, .sides].contains(m)
        return VStack(spacing: 2) {
            if wide {
                HStack(spacing: 6) {
                    Text("Сет").frame(width: 44)
                    Text("Минулого").frame(maxWidth: .infinity).lineLimit(1).minimumScaleFactor(0.7)
                    if m != .body { Text(m == .extra ? "+кг" : "кг").frame(width: 70) }
                    Text("Повт.").frame(width: 60)
                    Color.clear.frame(width: 48, height: 1)
                }
                .font(.footnote.weight(.semibold)).foregroundStyle(Color.quiet).padding(.horizontal, 6).padding(.top, 4).accessibilityHidden(true)
            }
            ForEach(b.rows) { r in
                if let j = b.rows.firstIndex(where: { $0.id == r.id }) {
                    line(b, i, j, b.previous(j, in: past), wide).id(r.id.uuidString)
                    if let a = s.db.active, a.last == r.id, a.deadline != nil { pause(r) }
                }
            }
        }
        .monospacedDigit().padding(6).background(Color.panel, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
    /// Відлік після щойно виконаного підходу.
    func pause(_ r: Row) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { t in
            let left = s.db.active?.left(t.date) ?? 0
            HStack(spacing: 10) {
                Track(value: Double(left) / Double(max(1, r.rest)), style: Color.brand, height: 6)
                Text(clock(left)).font(.footnote.weight(.bold)).foregroundStyle(Color.accentInk)
            }.frame(height: 20).padding(.horizontal, 12)
        }.accessibilityHidden(true)
    }
    func line(_ b: Block, _ i: Int, _ j: Int, _ old: Row?, _ wide: Bool) -> some View {
        let r = b.rows[j], m = b.ex.mode
        let active = b.rows.firstIndex(where: \.open) == j
        return VStack(alignment: .leading, spacing: 4) {
            if !wide { copy(old, r, m) }
            HStack(spacing: 6) {
                menu(b, i, j)
                if wide { copy(old, r, m).frame(maxWidth: .infinity) }
                inputs(r, m, wide)
                check(b, r, j)
            }
            if m == .cardio { cardio(r) }
            if (m == .time || m == .cardio) && r.open { stopwatch(r) }
            if !r.note.isEmpty || !r.effort.isEmpty { Text([r.effort, r.note].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).foregroundStyle(Color.quiet).padding(.leading, 44) }
            if invalid == r.id { Text("Заповніть вагу й повторення числами.").font(.subheadline).foregroundStyle(Color.record).padding(.leading, 44) }
        }
        .padding(.vertical, 4).padding(.horizontal, 6)
        .background(r.done ? Color.done : (active ? hue.mark.opacity(0.16) : .clear), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay { if active { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(hue.mark, lineWidth: 2) } }
        .opacity(r.skip ? 0.55 : 1)
    }
    func menu(_ b: Block, _ i: Int, _ j: Int) -> some View {
        let r = b.rows[j], n = b.rows.prefix(j + 1).filter { $0.kind != "W" }.count
        return Menu {
            Button("Тип, пауза, запас, примітка", systemImage: "slider.horizontal.3") { hide(); editing = r }
            Button("Дублювати", systemImage: "plus.square.on.square") { s.change { $0.plan.blocks[i].rows.insert(r.fresh(), at: j + 1) } }
            Button("Перемістити вгору", systemImage: "arrow.up") { s.change { $0.plan.blocks[i].rows.swapAt(j, j - 1) } }.disabled(j == 0)
            Button("Перемістити вниз", systemImage: "arrow.down") { s.change { $0.plan.blocks[i].rows.swapAt(j, j + 1) } }.disabled(j + 1 >= b.rows.count)
            if r.done { Button("Скасувати виконання", systemImage: "arrow.uturn.backward") { s.change { $0.undo(r.id) } } }
            else { Button(r.skip ? "Повернути" : "Пропустити", systemImage: "forward.end") { s.change { $0.plan.blocks[i].rows[j].skip.toggle(); $0.advance() } } }
            Button("Видалити", systemImage: "trash", role: .destructive) {
                hide()
                s.change { a in
                    if r.done { a.undo(r.id) }
                    a.plan.blocks[i].rows.removeAll { $0.id == r.id }
                    a.advance()
                }
            }
        } label: { Text(r.kind == "S" ? "\(n)" : r.kind).digits(24).foregroundStyle(r.kind == "S" ? Color.words : Color.record).lineLimit(1).minimumScaleFactor(0.5).frame(width: 44, height: 44).contentShape(Rectangle()) }
            .accessibilityLabel(r.kind == "W" ? "Розминка, дії" : "Підхід \(n), дії")
    }
    @ViewBuilder func inputs(_ r: Row, _ m: Mode, _ wide: Bool) -> some View {
        switch m {
        case .cardio: MinuteInput(seconds: binding(r).reps).frame(maxWidth: .infinity)
        case .time: input("Секунди", r, "n").frame(maxWidth: .infinity)
        case .body: input("Повторення", r, "n").frame(width: wide ? 60 : nil)
        case .sides:
            VStack(spacing: 4) {
                HStack(spacing: 6) { Text("Ліва").font(.subheadline).frame(minWidth: 54, alignment: .leading); input("Ліворуч, кг", r, "w"); input("Ліворуч, повторення", r, "n") }
                HStack(spacing: 6) { Text("Права").font(.subheadline).frame(minWidth: 54, alignment: .leading); input("Праворуч, кг", r, "x"); input("Праворуч, повторення", r, "y") }
            }
        default:
            input("Вага, кг", r, "w").frame(width: wide ? 70 : nil)
            input("Повторення", r, "n").frame(width: wide ? 60 : nil)
        }
    }
    func input(_ name: String, _ r: Row, _ key: Character) -> some View {
        TextField("—", text: text(r, key))
            .keyboardType(key == "w" || key == "x" ? .decimalPad : .numberPad)
            .font(.title3.weight(.bold))
            .foregroundStyle(Color.words)
            .multilineTextAlignment(.center)
            .focused($field, equals: r.id.uuidString + String(key))
            .frame(minHeight: 44)
            .background(r.done ? .clear : Color.raised, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay { if field == r.id.uuidString + String(key) { RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Color.brand, lineWidth: 2) } }
            .accessibilityLabel(name)
    }
    @ViewBuilder func check(_ b: Block, _ r: Row, _ j: Int) -> some View {
        if r.done || r.skip {
            Image(systemName: r.done ? "checkmark" : "minus").font(.headline)
                .foregroundStyle(r.done ? Color.ink : Color.quiet).frame(width: 36, height: 36)
                .background(r.done ? Color.tick : .clear, in: Circle()).frame(width: 48, height: 44)
                .accessibilityLabel(r.done ? "Виконано" : "Пропущено")
        } else {
            Button { complete(b, r) } label: {
                Image(systemName: "checkmark").font(.subheadline.bold()).foregroundStyle(Color.quiet)
                    .frame(width: 36, height: 36).overlay(Circle().strokeBorder(Color.quiet, lineWidth: 2)).frame(width: 48, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Виконати підхід \(j + 1)")
        }
    }
    func copy(_ old: Row?, _ r: Row, _ m: Mode) -> some View {
        Button {
            guard let old else { return }
            var x = r
            x.kg = old.kg; x.reps = old.reps; x.right = old.right; x.rightKG = old.rightKG; x.km = old.km; x.speed = old.speed; x.grade = old.grade
            binding(r).wrappedValue = x
        } label: {
            Text(old?.result(m) ?? "—").foregroundStyle(Color.quiet).lineLimit(1).minimumScaleFactor(0.8).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(old == nil || r.done)
        .accessibilityLabel("Минулого разу " + (old?.result(m) ?? "немає даних")).accessibilityHint("Копіює значення в поля")
    }
    func cardio(_ r: Row) -> some View {
        let v = binding(r)
        return HStack(spacing: 6) {
            extra("км", v.km); extra("км/год", v.speed); extra("нахил, %", v.grade)
        }.padding(.leading, 50)
    }
    func extra(_ name: String, _ t: Binding<String>) -> some View {
        VStack(spacing: 2) {
            TextField("—", text: t).keyboardType(.decimalPad).multilineTextAlignment(.center).frame(minHeight: 44).background(Color.raised, in: RoundedRectangle(cornerRadius: 10)).accessibilityLabel(name)
            Text(name).font(.caption).foregroundStyle(Color.quiet)
        }
    }
    func stopwatch(_ r: Row) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { t in
            let run = r.watchStart.map { max(0, Int((s.db.active?.pause ?? t.date).timeIntervalSince($0))) }
            Button(run.map { clock($0) + " · Зупинити" } ?? "Запустити секундомір", systemImage: run == nil ? "stopwatch" : "stop.fill") {
                var x = r
                if let start = r.watchStart { x.reps = String(max(1, Int(Date().timeIntervalSince(start)))); x.watchStart = nil } else { x.watchStart = .now }
                binding(r).wrappedValue = x
            }.buttonStyle(QuietButton()).disabled(s.db.active?.pause != nil)
        }
    }

    // MARK: Введення
    func binding(_ r: Row) -> Binding<Row> {
        Binding(get: { s.db.active?.plan.blocks.lazy.flatMap(\.rows).first { $0.id == r.id } ?? r }, set: { v in
            if invalid == r.id { invalid = nil }
            s.change { a in
                for i in a.plan.blocks.indices {
                    if let j = a.plan.blocks[i].rows.firstIndex(where: { $0.id == r.id }) {
                        // Порожнє поле під час виправлення виконаного підходу не затирає збережений результат.
                        if !v.done || v.valid(a.plan.blocks[i].ex.mode) { a.plan.blocks[i].rows[j] = v }
                        return
                    }
                }
            }
        })
    }
    /// Поля лівого боку переносяться праворуч, доки сторони однакові.
    func text(_ r: Row, _ key: Character) -> Binding<String> {
        let row = binding(r)
        let path: WritableKeyPath<Row, String> = key == "w" ? \.kg : (key == "x" ? \.rightKG : (key == "y" ? \.right : \.reps))
        return Binding(get: { row.wrappedValue[keyPath: path] }, set: { value in
            var x = row.wrappedValue
            guard x[keyPath: path] != value else { return }
            if key == "w" && x.rightKG == x.kg { x.rightKG = value }
            if key == "n" && x.right == x.reps { x.right = value }
            x[keyPath: path] = value
            row.wrappedValue = x
        })
    }
    func focused() -> (Block, Row, Character)? {
        guard let field, let key = field.last else { return nil }
        for b in s.db.active?.plan.blocks ?? [] {
            if let r = b.rows.first(where: { $0.id.uuidString == field.dropLast() }) { return (b, r, key) }
        }
        return nil
    }
    func fields(_ m: Mode) -> [Character] {
        switch m {
        case .sides: return ["w", "n", "x", "y"]
        case .body, .time: return ["n"]
        case .cardio: return []
        default: return ["w", "n"]
        }
    }
    func forward() {
        guard let (b, r, key) = focused() else { hide(); return }
        let list = fields(b.ex.mode)
        if let k = list.firstIndex(of: key), k + 1 < list.count { field = r.id.uuidString + String(list[k + 1]); return }
        if let j = b.rows.firstIndex(where: { $0.id == r.id }), let next = b.rows.dropFirst(j + 1).first(where: \.open), let first = list.first { field = next.id.uuidString + String(first) } else { hide() }
    }
    func bump(_ direction: Double) {
        guard let (b, r, key) = focused() else { return }
        let target = text(r, key), heavy = key == "w" || key == "x"
        let allowed = heavy ? s.db.available(b.ex).sorted() : []
        let now = number(target.wrappedValue) ?? 0
        if !allowed.isEmpty, let v = direction > 0 ? allowed.first(where: { $0 > now }) : allowed.last(where: { $0 < now }) { target.wrappedValue = ua(v); return }
        target.wrappedValue = ua(max(0, now + direction * (heavy ? s.db.step(b.ex) : 1)))
    }
    func complete(_ b: Block, _ r: Row) {
        // Другий швидкий дотик не повинен закрити наступний підхід.
        guard Date().timeIntervalSince(lastTap) > 0.5 else { return }
        let now = binding(r).wrappedValue
        guard now.valid(b.ex.mode) else {
            invalid = r.id
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            if number(now.kg) == nil, fields(b.ex.mode).contains("w") { field = r.id.uuidString + "w" }
            else if fields(b.ex.mode).contains("n") { field = r.id.uuidString + "n" }
            return
        }
        lastTap = .now
        hide()
        var ended = false
        s.change { a in
            guard let k = a.plan.blocks.firstIndex(where: { $0.id == b.id }), let l = a.plan.blocks[k].rows.firstIndex(where: { $0.id == r.id }) else { return }
            try a.check(k, l, now: .now)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            ended = a.pending.isEmpty
        }
        if ended { finish = true }
    }
    @ViewBuilder func editor(_ a: Session, _ r: Row) -> some View {
        if let b = a.plan.blocks.first(where: { $0.rows.contains { $0.id == r.id } }) {
            NavigationStack {
                Form { Section { RowEdit(r: binding(r), mode: b.ex.mode) }.card() }.journal()
                    .navigationTitle("Підхід").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { editing = nil } } }
            }
        }
    }
    func replace(_ permanent: Bool) {
        guard let e = alternative, let b = source, let a = s.db.active, let i = a.plan.blocks.firstIndex(where: { $0.id == b.id }) else { return }
        let past = s.db.past(e).first
        s.change { $0.replace(i, with: e, previous: past) }
        if permanent, let p = s.db.plans.firstIndex(where: { $0.id == a.original.id }), let k = s.db.plans[p].blocks.firstIndex(where: { $0.id == b.id }) {
            var t = s.db.plans[p].blocks[k]
            t.ex = e
            for j in t.rows.indices {
                let known = past.flatMap { $0.working.indices.contains(j) ? $0.working[j] : $0.working.last }
                t.rows[j].kg = known?.kg ?? ""; t.rows[j].rightKG = known?.rightKG ?? ""
                t.rows[j].right = e.mode == .sides ? t.rows[j].reps : ""
            }
            s.db.plans[p].blocks[k] = t
        }
        alternative = nil; source = nil
    }

    // MARK: Нижня панель
    func bottom(_ a: Session) -> some View {
        VStack(spacing: 8) {
            if a.pause != nil {
                Button("Продовжити тренування") { s.change { $0.toggle(.now) } }.buttonStyle(MainButton())
            } else if a.deadline != nil {
                Rest(a: a)
            } else if let b = a.current, let j = a.next {
                HStack(spacing: 8) {
                    Button { complete(b, b.rows[j]) } label: { Label(nextLabel(a), systemImage: "checkmark").monospacedDigit() }
                        .buttonStyle(MainButton(fill: .tick)).accessibilityLabel("Виконати. " + nextLabel(a)).accessibilityIdentifier("complete")
                    if let id = a.last { Undo(id: id).buttonStyle(QuietButton(fill: false)) }
                }
            } else if !a.plan.blocks.isEmpty {
                Button("До підсумку") { finish = true }.buttonStyle(MainButton())
            }
            if music.connected { mini }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(Color.base.ignoresSafeArea())
    }
    var mini: some View {
        HStack(spacing: 10) {
            Button { player = true } label: {
                HStack(spacing: 10) {
                    AsyncImage(url: music.artwork) { $0.resizable().scaledToFit() } placeholder: { Image(systemName: "music.note").frame(width: 40, height: 40).background(Color.raised) }
                        .frame(width: 40, height: 40).clipShape(RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(music.title.isEmpty ? "Музика" : music.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(music.title.isEmpty ? "Вибрати плейлист" : music.artist).font(.subheadline).foregroundStyle(Color.quiet).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityHint("Відкриває музику")
            Controls(compact: true)
        }
    }
}

/// Відпочинок на помаранчевій картці: великий відлік, корекція та наступна дія.
struct Rest: View {
    @EnvironmentObject var s: Store
    let a: Session
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { t in
            let left = a.left(t.date)
            VStack(spacing: 10) {
                HStack(alignment: .center, spacing: 12) {
                    Text(clock(left)).digits(66).lineLimit(1).minimumScaleFactor(0.5).fixedSize().dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .accessibilityLabel("Відпочинок, залишилося " + clock(left)).accessibilityIdentifier("rest")
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("Далі " + (a.current?.ex.name ?? "")).font(.subheadline.bold()).lineLimit(2).multilineTextAlignment(.trailing)
                        Text(nextLabel(a)).font(.subheadline.weight(.medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                    }.dynamicTypeSize(...DynamicTypeSize.accessibility2)
                }
                Track(value: Double(left) / Double(max(1, total)), style: Color.ink, height: 8, back: Color.ink.opacity(0.18))
                HStack(spacing: 8) {
                    Button("−15 с") { s.change { $0.adjust(-15, now: .now) } }
                    Button("+30 с") { s.change { $0.adjust(30, now: .now) } }
                    Button("Пропустити") { s.change { $0.deadline = nil; $0.advance() } }.fixedSize()
                    if let id = a.last { Undo(id: id).fixedSize() }
                }.buttonStyle(GlassButton(tint: .ink)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                if let i = closed { spare(i) }
            }
            .foregroundStyle(Color.ink).padding(14).background(Color.brand, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
    }
    var total: Int { a.plan.blocks.lazy.flatMap(\.rows).first { $0.id == a.last }?.rest ?? 300 }
    /// Щойно закрита вправа, для якої підказка прогресії потребує підтвердження запасу.
    var closed: Int? {
        guard s.db.tips, let last = a.last, let i = a.plan.blocks.firstIndex(where: { $0.rows.contains { $0.id == last } }) else { return nil }
        let b = a.plan.blocks[i]
        return b.rows.contains(where: \.open) || ![Mode.load, .pair, .extra].contains(b.ex.mode) ? nil : i
    }
    func spare(_ i: Int) -> some View {
        let on = a.plan.blocks[i].working.allSatisfy(\.good)
        return Button { s.change { $0.confirm(i, good: !on) } } label: {
            Label("Техніка добра, запас 1–2 повтори", systemImage: on ? "checkmark.square.fill" : "square").frame(maxWidth: .infinity, alignment: .leading)
        }.font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink).frame(minHeight: 44).accessibilityValue(on ? "Так" : "Ні")
    }
}
struct Undo: View {
    @EnvironmentObject var s: Store
    let id: UUID
    var body: some View {
        Button { s.change { $0.undo(id) } } label: { Image(systemName: "arrow.uturn.backward").frame(width: 24) }
            .accessibilityLabel("Скасувати останній підхід").accessibilityIdentifier("undo")
    }
}
/// Хвилини кардіо. У журналі зберігаються секунди.
struct MinuteInput: View {
    @Binding var seconds: String
    @State private var text = ""
    @FocusState private var focus: Bool
    var body: some View {
        HStack(spacing: 6) {
            TextField("—", text: $text).keyboardType(.decimalPad).multilineTextAlignment(.center).focused($focus)
                .frame(minHeight: 44).background(Color.raised, in: RoundedRectangle(cornerRadius: 10)).accessibilityLabel("Тривалість, хвилини")
            Text("хв").foregroundStyle(Color.quiet)
        }
        .onAppear(perform: show)
        .onChange(of: seconds) { _, _ in if !focus { show() } }
        .onChange(of: text) { _, v in if focus { seconds = number(v).map { String(Int(($0 * 60).rounded())) } ?? "" } }
        .onChange(of: focus) { _, on in if !on { show() } }
    }
    func show() { text = number(seconds).map { ua(($0 / 60 * 100).rounded() / 100) } ?? "" }
}

struct Order: View {
    @EnvironmentObject var s: Store

    @Binding var open: Bool
    var body: some View {
        NavigationStack {
            List {
                if let a = s.db.active {
                    ForEach(a.plan.blocks) { b in
                        let done = b.rows.filter(\.done).count, left = b.rows.filter(\.open).count
                        Button {
                            s.change { t in t.index = t.plan.blocks.firstIndex { $0.id == b.id } ?? 0 }
                            open = false
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: left == 0 ? (done > 0 ? "checkmark.circle.fill" : "minus.circle") : (done > 0 ? "circle.lefthalf.filled" : "circle")).foregroundStyle(Color.accentInk)
                                Portrait(e: b.ex, size: 56)
                                VStack(alignment: .leading) {
                                    Text((b.group.isEmpty ? "" : b.group + " · ") + b.ex.name).foregroundStyle(Color.words)
                                    Text(left == 0 ? (done > 0 ? "Виконано" : "Пропущено") : "Виконано \(done) із \(b.rows.filter { !$0.skip }.count)").font(.subheadline).foregroundStyle(Color.quiet)
                                }
                                Spacer()
                                if a.current?.id == b.id { Text("Зараз").font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentInk) }
                            }.frame(minHeight: 44).contentShape(Rectangle())
                        }
                    }
                    .onMove { from, to in
                        s.change { t in
                            let id = t.current?.id
                            t.plan.blocks.move(fromOffsets: from, toOffset: to)
                            t.index = t.plan.blocks.firstIndex { $0.id == id } ?? 0
                        }
                    }
                    .card()
                }
            }
            .journal()
            .navigationTitle("Порядок вправ").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) { EditButton() }
                ToolbarItem(placement: .cancellationAction) { Button("Закрити") { open = false } }
            }
        }
    }
}
struct Ending: View {
    @EnvironmentObject var s: Store
    @Binding var finish: Bool
    @State private var discard = false
    func figure(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) { Text(value).digits(30).lineLimit(1).minimumScaleFactor(0.6); Text(name).font(.subheadline).foregroundStyle(Color.quiet) }.accessibilityElement(children: .combine)
    }
    var body: some View {
        NavigationStack {
            Form {
                if let a = s.db.active {
                    Section {
                        Flow(spacing: 20) {
                            figure("Тривалість", duration(a.elapsed(.now)))
                            figure("Обсяг", grouped(a.volume) + " кг")
                            figure("Підходи", "\(a.plan.blocks.reduce(0) { $0 + $1.working.count })")
                        }
                    }.card()
                    if !a.pending.isEmpty {
                        Section {
                            ForEach(a.pending) { b in
                                Button {
                                    s.change { t in t.index = t.plan.blocks.firstIndex { $0.id == b.id } ?? 0 }
                                    finish = false
                                } label: { LabeledContent(b.ex.name, value: sets(b.rows.filter(\.open).count)).foregroundStyle(Color.words) }
                            }
                        } header: { Text("Ще не виконано") } footer: { Text("Торкніться вправи, щоб повернутися до неї.") }.card()
                    }
                    let ready = a.plan.blocks.indices.filter { !a.plan.blocks[$0].working.isEmpty && [Mode.load, .pair, .extra].contains(a.plan.blocks[$0].ex.mode) }
                    if s.db.tips && !ready.isEmpty {
                        Section {
                            ForEach(ready, id: \.self) { i in
                                Toggle(a.plan.blocks[i].ex.name, isOn: Binding(get: { a.plan.blocks[i].working.allSatisfy(\.good) }, set: { v in s.change { $0.confirm(i, good: v) } }))
                            }
                        } header: { Text("Техніка добра, запас 1–2 повтори") } footer: { Text("Лише за цією позначкою Такт запропонує додати повторення або вагу.") }.card()
                    }
                    Section {
                        TextField("Самопочуття", text: Binding(get: { s.db.active?.mood ?? "" }, set: { v in s.change { $0.mood = v } }), axis: .vertical)
                        TextField("Наступного разу", text: Binding(get: { s.db.active?.note ?? "" }, set: { v in s.change { $0.note = v } }), axis: .vertical)
                    } header: { Text("Нотатки") }.card()
                    Section {
                        Button("Повернутися до тренування") { finish = false }.buttonStyle(QuietButton())
                        Button("Відкинути тренування", role: .destructive) { discard = true }.frame(maxWidth: .infinity, minHeight: 44)
                    }.card().listRowSeparator(.hidden)
                }
            }
            .journal()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let a = s.db.active {
                    Button(a.pending.isEmpty ? "Зберегти тренування" : "Зберегти лише виконане") { finish = false; s.close() }
                        .buttonStyle(MainButton()).disabled(!a.plan.blocks.flatMap(\.rows).contains(where: \.done)).accessibilityIdentifier("save")
                        .padding(.horizontal, 16).padding(.vertical, 10).background(Color.base)
                }
            }
            .navigationTitle("Завершення").navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Відкинути тренування?", isPresented: $discard, titleVisibility: .visible) {
                Button("Відкинути без збереження", role: .destructive) { finish = false; s.close(discard: true) }
            } message: { Text("Усі підходи цього заняття буде втрачено.") }
        }
    }
}

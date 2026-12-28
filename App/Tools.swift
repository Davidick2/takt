import SwiftUI
import TaktCore

struct Warmup: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) var dismiss
    let b: Block
    @State var pct = [40,60,80]
    @State var reps = [10,6,3]
    func weight(_ i: Int) -> Double? {
        guard let w = number(b.rows.first(where:{$0.kind != "W"})?.kg ?? "") else { return nil }
        let v = w*Double(pct[i])/100, step = max(0.001,s.db.step(b.ex))
        let allowed = s.db.available(b.ex)
        if !allowed.isEmpty { return allowed.filter{$0 <= w}.min{abs($0-v)<abs($1-v)} }
        return min(w,(v/step).rounded()*step)
    }
    var body: some View {
        NavigationStack {
            Form {
                ForEach(0..<3,id:\.self) { i in
                    Section("W · "+(weight(i).map { ua($0)+" кг" } ?? "спершу вкажіть робочу вагу")) {
                        Stepper("\(pct[i]) %",value:$pct[i],in:5...100,step:5)
                        Stepper("\(reps[i]) повт.",value:$reps[i],in:1...30)
                    }
                }
                Button("Вставити розминку") {
                    s.change { a in
                        guard let j = a.plan.blocks.firstIndex(where:{$0.id == b.id}) else { return }
                        var rows = [Row]()
                        for i in pct.indices {
                            var r = Row(); r.kind = "W"; r.kg = fmt(weight(i) ?? 0); r.reps = String(reps[i]); if b.ex.mode == .sides { r.right = r.reps; r.rightKG = r.kg }; r.rest = 60
                            if !(b.rows+rows).contains(where:{$0.kind == "W" && $0.kg == r.kg && $0.reps == r.reps}) { rows.append(r) }
                        }
                        a.plan.blocks[j].rows.insert(contentsOf:rows,at:0)
                    }
                    dismiss()
                }.disabled(pct.indices.contains{weight($0) == nil})
            }.journal().navigationTitle("Розминка").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Скасувати") { dismiss() } } }
        }
    }
}
struct Plates: View {
    @EnvironmentObject var s: Store
    @State var target = "125"
    @State private var extra = ""
    var stock: [Double: Int] {
        var r = [Double: Int]()
        for (k, v) in s.db.stock { if let n = number(k) { r[n] = v } }
        return r
    }
    var body: some View {
        Form {
            Section {
                LabeledContent("Ціль, кг") { TextField("—", text: $target).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                LabeledContent("Гриф, кг") { TextField("—", text: $s.db.bar).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
            }.monospacedDigit().card()
            Section("На один бік") { answer }.monospacedDigit().card()
            Section {
                ForEach(stock.keys.sorted(by: >), id: \.self) { k in
                    Stepper(value: Binding(get: { s.db.stock[fmt(k)] ?? 0 }, set: { s.db.stock[fmt(k)] = $0 }), in: 0...20, step: 2) {
                        HStack(spacing: 10) {
                            Circle().fill(Barbell.color(k)).overlay(Circle().stroke(Color.quiet.opacity(0.5), lineWidth: 1)).frame(width: 18, height: 18).accessibilityHidden(true)
                            Text(ua(k) + " кг · \(stock[k] ?? 0) шт.")
                        }
                    }
                }
                HStack {
                    TextField("Інший номінал, кг", text: $extra).keyboardType(.decimalPad)
                    Button("Додати пару") { if let n = number(extra), n >= 0.1, n <= 100 { s.db.stock[fmt(n)] = 2; extra = "" } }.disabled((number(extra) ?? 0) < 0.1)
                }
            } header: { Text("Наявні диски") } footer: { Text("Кількість указана разом для обох боків.") }.monospacedDigit().card()
        }
        .journal().navigationTitle("Диски").navigationBarTitleDisplayMode(.inline)
    }
    @ViewBuilder var answer: some View {
        if let t = number(target), let b = number(s.db.bar) {
            let ways = plates(b, stock: stock), key = Int((t * 1000).rounded())
            if let side = ways[key] {
                Barbell(side: side).frame(maxWidth: .infinity).frame(height: 150).padding(.vertical, 6)
                Text(side.isEmpty ? "Лише гриф" : side.map(ua).joined(separator: " + ")).font(.title.weight(.heavy)).accessibilityIdentifier("plates")
            } else {
                let near = [ways.keys.filter { $0 < key }.max(), ways.keys.filter { $0 > key }.min()].compactMap { $0 }
                Text("Точна вага недоступна з цими дисками.")
                ForEach(near, id: \.self) { n in
                    Button("Показати " + ua(Double(n) / 1000) + " кг") { target = ua(Double(n) / 1000) }
                }
            }
        } else { Text("Вкажіть ціль і масу грифа.").foregroundStyle(Color.quiet) }
    }
}
struct Builder: View {
    @EnvironmentObject var s: Store
    @State var experience = 0
    @State var days = 0
    @State var equipped = true
    @State var preview = [Plan]()
    let bases = ["Усе тіло 2 дні","Усе тіло 3 дні","Верх / низ","Жим / тяга","Спліт"]
    let ids = [["squat bench row","rdl ohp lat"],["hack bench lat","press ohp row","rdl incline lat"],["bench lat shrug","hack legcurl calf","incline row curl","press ext calf"],["bench ohp down","lat row curl"],["bench fly down","row lat curl","hack legcurl ext","ohp lateral shrug","rdl calf crunch"]]
    func build(_ i: Int) -> [Plan] {
        ids[i].enumerated().map { n,line in
            var p = Plan("День \(n+1)")
            p.folder = bases[i]
            for id in line.split(separator:" ") {
                guard let e = s.catalog.first(where:{$0.id == String(id)}) else { continue }
                if let x = (!equipped || s.db.gear.contains(e.gear)) ? Optional(e):s.catalog.first(where:{$0.motion == e.motion && s.db.gear.contains($0.gear)}) {
                    var r = Row(); r.reps = "8"; if x.mode == .sides { r.right = "8" }
                    p.blocks.append(Block(x,(0..<(experience+2)).map{_ in r.fresh()}))
                }
            }
            return p
        }
    }
    var body: some View {
        List {
            Picker("Досвід",selection:$experience){ Text("Початок").tag(0); Text("З досвідом").tag(1) }
            Picker("Днів",selection:$days){ Text("Усі").tag(0); ForEach(2...5,id:\.self){ Text("\($0)").tag($0) } }
            Toggle("Інвентар Basic-Fit",isOn:$equipped)
            ForEach(bases.indices,id:\.self) { i in
                if (days == 0 || ids[i].count == days) && (experience > 0 || i != 4) {
                    Button(bases[i]) { preview = build(i) }
                }
            }
            if !preview.isEmpty {
                ForEach($preview) { $p in
                    Section(p.title) {
                        TextField("Назва",text:$p.title)
                        ForEach($p.blocks) { $b in NavigationLink { BlockEdit(b:$b) } label:{ Outline(b:b) } }
                        if p.blocks.isEmpty { Text("Немає відповідного інвентарю") }
                    }
                }
                Button("Додати в шаблони") { s.db.install(preview); preview = [] }.disabled(preview.contains{$0.blocks.isEmpty})
            }
        }.journal().navigationTitle("Конструктор")
    }
}
struct Gym: View {
    @EnvironmentObject var s: Store
    var body: some View {
        Form {
            ForEach(Set(s.catalog.map(\.gear)).sorted(),id:\.self) { g in
                Section(g) {
                    Toggle("Доступно",isOn:Binding(get:{s.db.gear.contains(g)},set:{ on in
                        if on { s.db.gear.insert(g) } else { s.db.gear.remove(g) }
                    }))
                    Stepper("Крок ваги "+ua(s.db.steps[g] ?? 2.5)+" кг",value:Binding(get:{s.db.steps[g] ?? 2.5},set:{s.db.steps[g] = $0}),in:0.25...50,step:0.25)
                    TextField("Доступні ваги через пробіл, наприклад 10 12,5 15",text:Binding(get:{s.db.weights[g] ?? ""},set:{s.db.weights[g] = $0}))
                }
            }
        }.journal().navigationTitle("Basic-Fit")
    }
}
let labels = ["ккал","Білки","Жири","Вуглеводи"]
struct Nutrition: View {
    @EnvironmentObject var s: Store
    @State var food = Food()
    @State var recipe = Food()
    @State var date = Date()
    var entries: [Food] { s.db.foods.filter{calendar.isDate($0.date,inSameDayAs:date)} }
    func totals(_ a: [Double]) -> String { zip(labels,a).map{$0+" "+ua(($1*10).rounded()/10)}.joined(separator:" · ") }
    var body: some View {
        Form {
            DatePicker("День",selection:$date,displayedComponents:.date)
            dayTotal(entries.reduce([0.0,0,0,0]){zip($0,$1.total).map(+)}).card()
            ForEach(entries) { f in
                DisclosureGroup(f.name+" · "+totals(f.total)) {
                    ForEach(f.parts) { p in Text(p.name+" · "+fmt(p.grams)+" г") }
                    if !f.parts.isEmpty { Button("Ще порція") { var x = f; x.id = UUID(); s.db.foods.append(x) } }
                    Button("Прибрати") { s.db.foods.removeAll{$0.id == f.id} }
                }
            }
            Section("Продукт · значення на 100 г") {
                TextField("Продукт",text:$food.name)
                numeric("Грами",$food.grams)
                ForEach(0..<4,id:\.self){ i in numeric(labels[i],$food.nutrients[i]) }
                Button("Записати продукт") { food.date = date; s.db.foods.append(food); food = Food() }.disabled(food.name.isEmpty)
                Button("До рецепта") { recipe.parts.append(food); food = Food() }.disabled(food.name.isEmpty)
            }
            if !recipe.parts.isEmpty {
                TextField("Назва рецепта",text:$recipe.name)
                ForEach(recipe.parts){ Text($0.name+" · "+fmt($0.grams)+" г") }
                Stepper("Порцій · \(recipe.portions)",value:$recipe.portions,in:1...100)
                Text(totals(recipe.total))
                Button("Записати одну порцію") { recipe.date = date; s.db.foods.append(recipe); recipe = Food() }.disabled(recipe.name.isEmpty)
            }
        }.journal().navigationTitle("Харчування")
    }
    /// Калорії дня й частки білків, жирів і вуглеводів за їхньою енергією.
    func dayTotal(_ t: [Double]) -> some View {
        let energy = [t[1] * 4, t[2] * 9, t[3] * 4], sum = max(1, energy.reduce(0, +)), colors = [Hue.blue, Hue.coral, Hue.lime]
        return VStack(spacing: 14) {
            Arc(parts: (0..<3).map { Arc.Part(share: energy[$0] / sum, color: colors[$0].fill) })
                .frame(maxWidth: 260).frame(height: 130)
                .overlay(alignment: .bottom) { VStack(spacing: 0) { Text(grouped(t[0])).digits(36).lineLimit(1).minimumScaleFactor(0.5); Text("ккал").font(.subheadline).foregroundStyle(Color.quiet) }.padding(.horizontal, 34).dynamicTypeSize(...DynamicTypeSize.xxxLarge) }
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    VStack(spacing: 2) {
                        Text(ua((t[i + 1] * 10).rounded() / 10) + " г").font(.title3.weight(.heavy)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                        HStack(spacing: 5) { Circle().fill(colors[i].fill).frame(width: 9, height: 9); Text(labels[i + 1]).font(.subheadline).foregroundStyle(Color.quiet).lineLimit(1).minimumScaleFactor(0.7) }
                    }.frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 8)
        .accessibilityElement(children: .ignore).accessibilityLabel(totals(t))
    }
    func numeric(_ t: String,_ v: Binding<Double>) -> some View {
        DecimalInput(title:t,value:v)
    }
}

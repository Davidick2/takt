import Foundation

public struct Session: Identifiable, Codable, Equatable {
    public var id = UUID(), start: Date, zone = TimeZone.current.identifier, original: Plan, plan: Plan
    public var end: Date?, pause: Date?, deadline: Date?, last: UUID?, batch: UUID?, source: String?
    public var paused = 0.0, index = 0, mood = "", note = "", revision = UUID()
    public init(_ p: Plan, now: Date = Date()) {
        original = p; plan = p; start = now
        for i in plan.blocks.indices { plan.blocks[i].rows = p.blocks[i].rows.map { $0.fresh() } }
    }
    public var volume: Double { plan.blocks.reduce(0) { $0 + $1.volume } }
    public var current: Block? { plan.blocks.indices.contains(index) ? plan.blocks[index] : nil }
    public var next: Int? { current?.rows.firstIndex(where: \.open) }
    public var pending: [Block] { plan.blocks.filter { $0.rows.contains(where: \.open) } }
    public func elapsed(_ now: Date) -> Int { max(0,Int((end ?? pause ?? now).timeIntervalSince(start) - paused)) }
    public func left(_ now: Date) -> Int { max(0,Int(ceil(deadline?.timeIntervalSince(pause ?? now) ?? 0))) }
    public mutating func toggle(_ now: Date) {
        if let p = pause {
            let d = now.timeIntervalSince(p)
            paused += d; deadline = deadline?.addingTimeInterval(d); pause = nil
            for i in plan.blocks.indices {
                for j in plan.blocks[i].rows.indices {
                    let t = plan.blocks[i].rows[j].watchStart
                    plan.blocks[i].rows[j].watchStart = t?.addingTimeInterval(d)
                }
            }
        } else { pause = now }
    }
    public mutating func adjust(_ seconds: Int, now: Date) {
        let n = left(now) + seconds
        deadline = n > 0 ? (pause ?? now).addingTimeInterval(Double(n)) : nil
    }
    public mutating func advance() {
        if next != nil { return }
        let indices = plan.blocks.indices.filter { plan.blocks[$0].rows.contains(where: \.open) }
        index = indices.first(where: { $0 > index }) ?? indices.first ?? min(index,max(0,plan.blocks.count-1))
    }
    public mutating func check(_ i: Int, _ j: Int, now: Date) throws {
        guard pause == nil else { throw Failure.paused }
        guard plan.blocks.indices.contains(i), plan.blocks[i].rows.indices.contains(j) else { return }
        let b = plan.blocks[i], r = b.rows[j]
        guard r.open else { return }
        guard r.valid(b.ex.mode) else { throw Failure.invalid }
        plan.blocks[i].rows[j].done = true; plan.blocks[i].rows[j].watchStart = nil
        index = i; last = r.id
        if !b.group.isEmpty, let k = plan.blocks.indices.first(where: { $0 > i && plan.blocks[$0].group == b.group && plan.blocks[$0].rows.contains(where: \.open) }) {
            index = k; deadline = nil; return
        }
        if !b.group.isEmpty, let k = plan.blocks.indices.first(where: { plan.blocks[$0].group == b.group && plan.blocks[$0].rows.contains(where: \.open) }) { index = k }
        advance()
        deadline = pending.isEmpty || r.rest == 0 ? nil : now.addingTimeInterval(Double(r.rest))
    }
    public mutating func undo(_ id: UUID) {
        for i in plan.blocks.indices {
            if let j = plan.blocks[i].rows.firstIndex(where: { $0.id == id }) {
                plan.blocks[i].rows[j].done = false; index = i
                if last == id { deadline = nil; last = nil }
                return
            }
        }
    }
    public mutating func replace(_ i: Int, with e: Exercise, previous: Block?) {
        guard plan.blocks.indices.contains(i) else { return }
        var b = plan.blocks[i]
        let open = b.rows.filter(\.open).isEmpty ? [Row()] : b.rows.filter(\.open)
        let n = open.count
        b.rows.removeAll { !$0.done }
        var alt = Block(e, (0..<max(1,n)).map { j in
            if let past = previous, past.ex.key == e.key, past.working.indices.contains(j) { return past.working[j].fresh() }
            let old = open[min(j,open.count-1)]
            var r = Row()
            r.kind = old.kind; r.rest = old.rest; r.low = old.low; r.high = old.high; r.reps = String(old.low)
            if e.mode == .sides { r.right = r.reps }
            return r
        })
        alt.group = b.group
        plan.blocks[i] = alt
        if !b.rows.isEmpty { plan.blocks.insert(b, at:i); index = i+1 } else { index = i }
    }
    /// Переносить вправу в кінець без втрати цілей і виконаних підходів.
    public mutating func postpone(_ i: Int) {
        guard plan.blocks.indices.contains(i), plan.blocks.count > 1 else { return }
        let item = plan.blocks.remove(at: i)
        plan.blocks.append(item)
        index = min(i, plan.blocks.count - 1)
        advance()
    }
    /// Робить суперсет із наступною вправою або додає її до наявного.
    public mutating func link(_ i: Int) {
        guard plan.blocks.indices.contains(i), plan.blocks.indices.contains(i + 1) else { return }
        let used = Set(plan.blocks.map(\.group))
        let free = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { String($0) }.first { !used.contains($0) } ?? "A"
        let key = plan.blocks[i].group.isEmpty ? free : plan.blocks[i].group
        plan.blocks[i].group = key; plan.blocks[i + 1].group = key
    }
    /// Підтвердження техніки й запасу для всіх виконаних робочих підходів вправи.
    public mutating func confirm(_ i: Int, good: Bool) {
        guard plan.blocks.indices.contains(i) else { return }
        for j in plan.blocks[i].rows.indices where plan.blocks[i].rows[j].work {
            plan.blocks[i].rows[j].good = good
            if good && plan.blocks[i].rows[j].effort.isEmpty { plan.blocks[i].rows[j].effort = "RIR 2" }
            if !good && plan.blocks[i].rows[j].effort == "RIR 2" { plan.blocks[i].rows[j].effort = "" }
        }
    }
    public func finished(_ now: Date) throws -> Self {
        var s = self
        if s.pause != nil { s.toggle(now) }
        s.end = now; s.deadline = nil; s.index = 0
        for i in s.plan.blocks.indices {
            let b = s.plan.blocks[i]
            s.plan.blocks[i].rows = b.rows.filter(\.done)
            guard s.plan.blocks[i].rows.allSatisfy({ $0.valid(b.ex.mode) }) else { throw Failure.invalid }
        }
        s.plan.blocks.removeAll { $0.rows.isEmpty }
        if s.plan.blocks.isEmpty { throw Failure.empty }
        return s
    }
    public func stamp(_ format: String) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier:"uk_UA"); f.timeZone = TimeZone(identifier:zone); f.dateFormat = format
        return f.string(from:start)
    }
}
public struct Reading: Codable, Identifiable, Equatable {
    public var id = UUID(), date = Date(), name: String, value: Double
    public init(_ name: String, _ value: Double) { self.name = name; self.value = value }
}
public struct Food: Codable, Identifiable, Equatable {
    public var id = UUID(), date = Date(), name = "", grams = 100.0, nutrients = [0.0,0,0,0], portions = 1, parts = [Food]()
    public init() {}
    public var total: [Double] {
        if parts.isEmpty { return nutrients.map { $0 * grams / 100 } }
        return parts.reduce([0.0,0,0,0]) { zip($0,$1.total).map(+) }.map { $0 / Double(max(1,portions)) }
    }
}
public struct Journal: Codable, Equatable {
    public var version = 2, name = "", plans = [Plan](), history = [Session](), active: Session?
    public var custom = [Exercise](), stars = Set<String>(), gear = Set(Exercise.all.map(\.gear))
    public var steps = [String:Double](), weights = [String:String](), readings = [Reading](), foods = [Food](), cards = [String]()
    /// Наявні диски, номінал і кількість штук, та маса грифа.
    public var stock = ["20":4,"10":2,"5":2,"2.5":2,"1.25":2], bar = "20"
    public var applied = Set<UUID>(), conflicts = [Session](), closed = Set<UUID>()
    public var theme = 1, goal = 0, signal = 0, welcome = true, focus = true, tips = true, nutrition = false, health = false, alerts = false
    public init() {}
    public mutating func install(_ list: [Plan]) {
        for p in list where p.seed == nil || !plans.contains(where: { $0.seed == p.seed }) { plans.append(p) }
        welcome = false
    }
    public func past(_ e: Exercise, before date: Date = .distantFuture) -> [Block] {
        history.filter { $0.start < date }.sorted { $0.start > $1.start }.compactMap { s in s.plan.blocks.first { $0.ex.key == e.key && !$0.working.isEmpty } }
    }
    public func step(_ e: Exercise) -> Double { steps[e.gear] ?? 2.5 }
    public func available(_ e: Exercise) -> [Double] { (weights[e.gear] ?? "").components(separatedBy:" ").compactMap(number) }
    public static func restore(_ data: Data) throws -> Journal {
        var raw = data
        // Поля, додані пізніше, отримують типові значення. Старі копії лишаються придатними.
        if var json = try JSONSerialization.jsonObject(with:data) as? [String:Any], [1,2].contains(json["version"] as? Int ?? 0) {
            guard json["plans"] != nil, json["history"] != nil else { throw Failure.format }
            let defaults = try JSONSerialization.jsonObject(with:JSONEncoder().encode(Journal())) as? [String:Any] ?? [:]
            for (key,value) in defaults where json[key] == nil { json[key] = value }
            raw = try JSONSerialization.data(withJSONObject:json)
        }
        var j = try JSONDecoder().decode(Self.self, from:raw)
        guard (1...2).contains(j.version), j.steps.values.allSatisfy({$0 > 0 && $0 <= 1000}), j.history.allSatisfy({$0.start.timeIntervalSince1970.isFinite && abs($0.start.timeIntervalSince1970) < 1e11}), j.active.map({$0.index >= 0 && $0.index < max(1,$0.plan.blocks.count)}) ?? true, Set(j.history.map(\.id)).count == j.history.count,
              Set(j.plans.map(\.id)).count == j.plans.count, j.history.allSatisfy({ $0.end != nil && $0.id != j.active?.id }),
              j.foods.allSatisfy({ $0.nutrients.count == 4 }), (0...2).contains(j.theme) else { throw Failure.format }
        let dates = j.history + [j.active].compactMap{$0}
        for a in dates {
            let values = [a.start,a.pause,a.deadline,a.end].compactMap{$0}
            guard values.allSatisfy({abs($0.timeIntervalSince1970) < 1e11}), abs(a.paused) < 1e11,
                  a.end == nil || a.end! >= a.start,TimeZone(identifier:a.zone) != nil else { throw Failure.format }
        }
        guard j.active?.end == nil, Set(j.custom.map(\.id)).count == j.custom.count,
              j.custom.allSatisfy({e in !Exercise.all.contains(where:{$0.id == e.id})}) else { throw Failure.format }
        if j.version == 1 { j.history.sort { $0.start > $1.start }; j.version = 2 }
        for p in j.plans + (j.history + [j.active].compactMap{$0}).map(\.plan) {
            guard (0...7).contains(p.day), Set(p.blocks.map(\.id)).count == p.blocks.count else { throw Failure.format }
            for b in p.blocks {
                guard Set(b.rows.map(\.id)).count == b.rows.count, b.rows.allSatisfy({ (1...999999).contains($0.low) && (!$0.done || $0.valid(b.ex.mode)) && $0.low <= $0.high && (0...86400).contains($0.rest) }) else { throw Failure.format }
            }
        }
        return j
    }
}
public struct Event: Codable, Identifiable {
    public var id = UUID(), base: UUID?, session: Session, finish: Bool
    public init(_ s: Session, base: UUID?, finish: Bool = false) { session = s; self.base = base; self.finish = finish }
}
public extension Journal {
    mutating func receive(_ e: Event) throws {
        guard !applied.contains(e.id) else { return }
        let s = e.session
        if closed.contains(s.id) || active?.revision != e.base || (active != nil && active?.id != s.id) || history.contains(where: {$0.id == s.id}) {
            if !conflicts.contains(where:{$0.revision == s.revision}) { conflicts.append(s) }
        } else if e.finish {
            history.insert(try s.finished(s.end ?? Date()),at:0); closed.insert(s.id); active = nil
        } else { active = s }
        applied.insert(e.id)
    }
}
public func plates(_ bar: Double, stock: [Double:Int]) -> [Int:[Double]] {
    var ways = [Int((bar*1000).rounded()):[Double]()]
    for w in stock.keys.sorted(by: >) where w > 0 {
        for _ in 0..<(max(0,stock[w] ?? 0)/2) {
            for (k,v) in ways {
                let t = k + Int((w*2000).rounded())
                if (ways[t]?.count ?? Int.max) > v.count+1 { ways[t] = v+[w] }
            }
        }
    }
    return ways
}

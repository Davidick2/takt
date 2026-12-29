import Foundation

public func number(_ s: String) -> Double? {
    guard let n = Double(s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")), n.isFinite, (0...1000000).contains(n) else { return nil }
    return n
}
public func fmt(_ n: Double) -> String {
    String(format: "%.3f", n).replacingOccurrences(of: "\\.?0+$", with: "", options: .regularExpression)
}
public func clock(_ n: Int) -> String { String(format: "%lld:%02lld", Int64(n / 60), Int64(n % 60)) }
public enum Mode: String, Codable, CaseIterable {
    case load, pair, sides, body, extra, time, cardio
    public var label: String {
        switch self {
        case .load: return "Загальна вага"
        case .pair: return "Пара · кг за одну"
        case .sides: return "Ліворуч / праворуч"
        case .body: return "Власна вага"
        case .extra: return "Додаткова вага"
        case .time: return "На час"
        case .cardio: return "Кардіо"
        }
    }
}
public struct Exercise: Codable, Identifiable, Hashable {
    public var id, name, en, es, muscle, secondary, gear, motion, cue, error: String
    public var mode: Mode
    public init(_ a: [String]) {
        id = a[0]; name = a[1]; en = a[2]; es = a[3]; muscle = a[4]; secondary = a[5]
        gear = a[6]; motion = a[7]; cue = a[8]; error = a[9]; mode = Mode(rawValue: a[10]) ?? .load
    }
    /// Збережені плани й журнал беруть м’язи з чинного каталогу, тож його виправлення діють і на давні записи.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); name = try c.decode(String.self, forKey: .name)
        en = try c.decode(String.self, forKey: .en); es = try c.decode(String.self, forKey: .es)
        muscle = try c.decode(String.self, forKey: .muscle); secondary = try c.decode(String.self, forKey: .secondary)
        gear = try c.decode(String.self, forKey: .gear); motion = try c.decode(String.self, forKey: .motion)
        cue = try c.decode(String.self, forKey: .cue); error = try c.decode(String.self, forKey: .error)
        mode = try c.decode(Mode.self, forKey: .mode)
        if let now = Self.index[id] { muscle = now.muscle; secondary = now.secondary }
    }
    static let index = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    public var key: String { [id,gear,mode.rawValue].joined(separator: "|") }
    public func matches(_ s: String) -> Bool {
        s.isEmpty || [name,en,es,id].contains { $0.localizedStandardContains(s) }
    }
    public static let all: [Exercise] = {
        guard let url = Bundle.module.url(forResource: "catalog", withExtension: "tsv"),
              let t = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return t.components(separatedBy: .newlines).map { $0.components(separatedBy: "\t") }.filter { $0.count == 11 }.map(Exercise.init)
    }()
}
public struct Row: Codable, Identifiable, Equatable {
    public var id = UUID()
    public var kg = "", reps = "", right = "", rightKG = "", km = "", speed = "", grade = "", note = "", effort = ""
    public var kind = "S", rest = 120, low = 8, high = 12
    public var done = false, skip = false, good = false
    public var watchStart: Date?
    public init() {}
    public var open: Bool { !done && !skip }
    public var work: Bool { done && !skip && kind != "W" }
    /// Запас 1–2 повторення, підтверджений користувачем.
    public var spare: Bool { ["1","2","RIR 1","RIR 2","RPE 8","RPE 9"].contains(effort) }
    public func fresh() -> Self {
        var r = self
        r.id = UUID(); r.done = false; r.skip = false; r.watchStart = nil; r.good = false; r.effort = ""
        return r
    }
    public func valid(_ m: Mode) -> Bool {
        guard let n = Int(reps), (1...999999).contains(n) else { return false }
        switch m {
        case .body,.time: return true
        case .cardio: return [km,speed,grade].allSatisfy { $0.isEmpty || number($0) != nil }
        case .sides: return number(kg) != nil && number(rightKG) != nil && (1...999999).contains(Int(right) ?? 0)
        default: return number(kg) != nil
        }
    }
    public func volume(_ m: Mode) -> Double {
        guard work, valid(m), ![Mode.body,.time,.cardio].contains(m) else { return 0 }
        let v = (number(kg) ?? 0) * (number(reps) ?? 0)
        return m == .pair ? v * 2 : v + (m == .sides ? (number(rightKG) ?? 0) * (number(right) ?? 0) : 0)
    }
    public func result(_ m: Mode) -> String {
        if m == .cardio || m == .time { return clock(Int(reps) ?? 0) + (km.isEmpty ? "" : " · \(km) км") }
        if m == .body { return reps }
        func pair(_ w: String, _ n: String) -> String { (w.isEmpty ? "—" : w.replacingOccurrences(of: ".", with: ",")) + " × " + (n.isEmpty ? "—" : n) }
        let left = pair(kg, reps)
        if m == .sides { let other = pair(rightKG, right); return left == other ? left : left + " / " + other }
        return (m == .extra && !kg.isEmpty ? "+" : "") + left
    }
    public var estimate: Double? {
        guard work, let w = number(kg), let n = Int(reps), (1...10).contains(n) else { return nil }
        return n == 1 ? w : w * (1 + Double(n)/30)
    }
}
public struct Block: Codable, Identifiable, Equatable {
    public var id = UUID(), ex: Exercise, rows: [Row], note = "", group = ""
    public init(_ e: Exercise, _ sets: [Row] = [Row()]) { ex = e; rows = sets }
    public var working: [Row] { rows.filter(\.work) }
    public var volume: Double { rows.reduce(0) { $0 + $1.volume(ex.mode) } }
    public var best: Row? { working.max { (number($0.kg) ?? 0, Int($0.reps) ?? 0) < (number($1.kg) ?? 0, Int($1.reps) ?? 0) } }
    public func previous(_ index: Int, in past: Block?) -> Row? {
        guard rows.indices.contains(index), rows[index].kind != "W", let past, past.ex.key == ex.key else { return nil }
        let i = rows.prefix(index).filter { $0.kind != "W" }.count
        return past.working.indices.contains(i) ? past.working[i] : nil
    }
    public func suggestion(step: Double, weights: [Double] = []) -> [Row]? {
        var r = working
        guard !r.isEmpty, [.pair,.extra,.load].contains(ex.mode), let w = number(r[0].kg),
              rows.filter({$0.kind != "W"}).count == r.count, r.allSatisfy({ $0.good && number($0.kg) == w && ($0.low...max($0.low,$0.high)).contains(Int($0.reps) ?? 0) }) else { return nil }
        if let i = r.indices.min(by: { (Int(r[$0].reps) ?? 0) < (Int(r[$1].reps) ?? 0) }), (Int(r[i].reps) ?? 0) < r[i].high {
            r[i].reps = String((Int(r[i].reps) ?? 0) + 1)
        } else {
            guard step > 0, r.allSatisfy(\.spare),
                  let next = weights.isEmpty ? Optional(w+step) : weights.filter({$0 > w}).min() else { return nil }
            for i in r.indices { r[i].kg = fmt(next); r[i].reps = String(r[i].low) }
        }
        return r.map { $0.fresh() }
    }
}
public struct Plan: Codable, Identifiable, Equatable {
    public var id = UUID(), title: String, blocks: [Block], day = 0, folder = "", level = "", note = "", archived = false
    public var seed: String?
    public init(_ name: String, _ items: [Block] = []) { title = name; blocks = items }
    public var count: Int { blocks.filter { $0.ex.mode != .cardio }.reduce(0) { $0 + $1.rows.filter { $0.kind != "W" && !$0.skip }.count } }
    public func copy() -> Plan {
        var p = self
        p.id = UUID(); p.seed = nil; p.archived = false
        for i in p.blocks.indices { p.blocks[i].id = UUID(); p.blocks[i].rows = p.blocks[i].rows.map { $0.fresh() } }
        return p
    }
}
public enum Failure: String, LocalizedError {
    case format = "Некоректний формат даних", invalid = "Перевірте вагу, повтори та час", paused = "Відновіть тренування", empty = "Немає виконаних підходів"
    public var errorDescription: String? { rawValue }
}
public func personal(_ data: Data) throws -> [Plan] {
    let lines = String(decoding: data, as: UTF8.self).components(separatedBy: .newlines).filter { !$0.isEmpty && !$0.hasPrefix("?") }
    var plans = [Plan]()
    for l in lines {
        let a = l.components(separatedBy: "|")
        guard a.count == 11, let day = Int(a[0]), [2,4,6].contains(day), let e = Exercise.all.first(where: {$0.id == a[2]}),
              let n = Int(a[4]), (1...50).contains(n), let lo = Int(a[5]), let hi = Int(a[6]), lo > 0, hi >= lo, hi <= 999999,
              let rest = Int(a[7]), (0...3600).contains(rest), a[3].isEmpty || number(a[3]) != nil else { throw Failure.format }
        if plans.last?.day != day {
            var p = Plan(a[1]); p.day = day; p.seed = "day\(day)"; plans.append(p)
        }
        var r = Row()
        r.kg = a[3]; r.low = lo; r.high = hi; r.rest = rest; r.reps = String(lo)
        if e.mode == .sides { r.right = r.reps; r.rightKG = r.kg }
        r.speed = a[8]; r.grade = a[9]
        var b = Block(e, (0..<n).map { _ in r.fresh() }); b.note = a[10]
        plans[plans.count-1].blocks.append(b)
    }
    guard plans.map(\.day) == [2,4,6] else { throw Failure.format }
    return plans
}
/// Необов’язкова зміна цілей особистого плану. Рядок файлу починається з «?».
public struct Variant: Identifiable {
    public let id: String, day: Int, title, detail, kg: String, reps: Int?, sets: Int?, rest: [Int]
    public static func read(_ data: Data) -> (name: String, list: [Variant]) {
        var name = "", list = [Variant]()
        for line in String(decoding: data, as: UTF8.self).components(separatedBy: .newlines) where line.hasPrefix("?") {
            let a = line.dropFirst().components(separatedBy: "|")
            if a.count == 2, a[0] == "name" { name = a[1] }
            guard a.count == 8, let day = Int(a[1]) else { continue }
            list.append(Variant(id: a[0], day: day, title: a[2], detail: a[3], kg: a[4], reps: Int(a[5]), sets: Int(a[6]), rest: a[7].components(separatedBy: " ").compactMap { Int($0) }))
        }
        return (name, list)
    }
    /// Повертає змінений блок або nil, якщо варіант прибирає вправу.
    public func apply(_ source: Block) -> Block? {
        var b = source
        if let sets { if sets == 0 { return nil }; b.rows = Array(b.rows.prefix(sets)) }
        for j in b.rows.indices {
            if !kg.isEmpty { b.rows[j].kg = kg; if b.ex.mode == .sides { b.rows[j].rightKG = kg } }
            if let reps {
                b.rows[j].reps = String(reps); if b.ex.mode == .sides { b.rows[j].right = String(reps) }
                b.rows[j].low = min(b.rows[j].low, reps); b.rows[j].high = max(b.rows[j].high, reps)
            }
            if rest.indices.contains(j) { b.rows[j].rest = rest[j] }
        }
        return b
    }
}

import Foundation

/// Число для показу українською, з десятковою комою. Для зберігання й CSV використовуйте `fmt`.
public func ua(_ n: Double) -> String { fmt(n).replacingOccurrences(of: ".", with: ",") }

public struct Guide {
    public let steps, mistakes: [String]
    static let all: [String: Guide] = {
        guard let url = Bundle.module.url(forResource: "technique", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        var result = [String: Guide]()
        for line in text.components(separatedBy: .newlines) {
            let a = line.components(separatedBy: "\t")
            guard a.count == 3 else { continue }
            result[a[0]] = Guide(steps: a[1].components(separatedBy: "|"), mistakes: a[2].components(separatedBy: "|"))
        }
        return result
    }()
}
public extension Exercise {
    var guide: Guide {
        // Точна техніка вправи важливіша за спільну для її руху.
        if let g = Guide.all[id] ?? Guide.all[motion] { return g }
        return Guide(steps: cue.isEmpty ? [] : [cue], mistakes: error.isEmpty ? [] : [error])
    }
}

public struct Record: Hashable, Identifiable {
    public enum Kind: String, CaseIterable { case weight, reps, volume }
    public let key, name: String
    public let kind: Kind
    public let value: String
    public var id: String { key + kind.rawValue }
    public var title: String {
        switch kind {
        case .weight: return "Найбільша вага"
        case .reps: return "Більше повторень з тією ж вагою"
        case .volume: return "Найбільший обсяг"
        }
    }
}
public extension Block {
    /// Повторення в робочих підходах. Для односторонніх вправ це сума обох боків.
    var reps: Int {
        guard ex.mode != .time, ex.mode != .cardio else { return 0 }
        return working.reduce(0) { sum, r in sum + (Int(r.reps) ?? 0) + (ex.mode == .sides ? Int(r.right) ?? 0 : 0) }
    }
    /// Пари «вага, повторення» для пошуку рекордів. Кожен бік окремо.
    internal var pairs: [(Double, Int)] {
        working.flatMap { r -> [(Double, Int)] in
            var list = [(number(r.kg) ?? 0, Int(r.reps) ?? 0)]
            if ex.mode == .sides { list.append((number(r.rightKG) ?? 0, Int(r.right) ?? 0)) }
            return list
        }
    }
}
/// Рекорди для кожного заняття за один прохід у порядку дат. Перша спроба є базою без відзнак.
public func recordBook(_ history: [Session]) -> [UUID: [Record]] {
    struct Best { var kg = 0.0, volume = 0.0, reps = [Double: Int]() }
    var best = [String: Best](), book = [UUID: [Record]]()
    for s in history.sorted(by: { $0.start < $1.start }) {
        var order = [String](), groups = [String: [Block]]()
        for b in s.plan.blocks where b.ex.mode != .cardio && b.ex.mode != .time && !b.working.isEmpty {
            if groups[b.ex.key] == nil { order.append(b.ex.key) }
            groups[b.ex.key, default: []].append(b)
        }
        var found = [Record]()
        for key in order {
            let blocks = groups[key] ?? [], name = blocks[0].ex.name
            let pairs = blocks.flatMap(\.pairs), volume = blocks.reduce(0) { $0 + $1.volume }
            let top = pairs.map(\.0).max() ?? 0
            let known = best[key]
            var now = known ?? Best()
            if let known {
                if top > known.kg { found.append(Record(key: key, name: name, kind: .weight, value: ua(top) + " кг")) }
                let better = pairs.filter { p in known.reps[p.0].map { p.1 > $0 } ?? false }.max { ($0.0, $0.1) < ($1.0, $1.1) }
                if let better {
                    let text = better.0 > 0 ? ua(better.0) + " × \(better.1)" : "\(better.1) повт."
                    found.append(Record(key: key, name: name, kind: .reps, value: text))
                }
                if volume > known.volume { found.append(Record(key: key, name: name, kind: .volume, value: ua(volume) + " кг")) }
            }
            now.kg = max(now.kg, top); now.volume = max(now.volume, volume)
            for p in pairs { now.reps[p.0] = max(now.reps[p.0] ?? 0, p.1) }
            best[key] = now
        }
        if !found.isEmpty { book[s.id] = found }
    }
    return book
}

/// Рівень за кількістю завершених занять. Вага на нього не впливає, пропуски його не знижують.
public struct Level: Equatable {
    public let number, from, to: Int
    public init(_ workouts: Int) {
        func start(_ n: Int) -> Int { (n - 1) * (n + 4) / 2 }
        var n = 1
        while start(n + 1) <= max(0, workouts) { n += 1 }
        number = n; from = start(n); to = start(n + 1)
    }
}

public struct Change: Identifiable {
    public let block: Block, before: Block?
    public var id: UUID { block.id }
    public var volume: Double { before.map { block.volume - $0.volume } ?? 0 }
    public var reps: Int { before.map { block.reps - $0.reps } ?? 0 }
}
public struct Comparison {
    public let changes: [Change]
    public var matched: Int { changes.filter { $0.before != nil }.count }
    public var volume: Double { changes.reduce(0) { $0 + $1.volume } }
    public var reps: Int { changes.reduce(0) { $0 + $1.reps } }
}
public extension Journal {
    /// Порівняння кожної вправи з її попереднім виконанням на тому самому обладнанні.
    func compare(_ s: Session) -> Comparison {
        Comparison(changes: s.plan.blocks.filter { !$0.working.isEmpty && $0.ex.mode != .cardio && $0.ex.mode != .time }.map { b in
            Change(block: b, before: past(b.ex, before: s.start).first)
        })
    }
    /// Скільки тижнів поспіль виконано ціль. Поточний незавершений тиждень серію не перериває.
    func streak(now: Date, calendar: Calendar) -> Int {
        guard goal > 0, let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return 0 }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.timeZone = calendar.timeZone; f.dateFormat = "yyyy-MM-dd"
        let days = Set(history.map { $0.stamp("yyyy-MM-dd") })
        var n = 0
        for i in 0...(history.count + 1) {
            guard let from = calendar.date(byAdding: .day, value: -7 * i, to: start), let to = calendar.date(byAdding: .day, value: 7, to: from) else { break }
            let a = f.string(from: from), b = f.string(from: to)
            if days.filter({ $0 >= a && $0 < b }).count >= goal { n += 1 } else if i > 0 { break }
        }
        return n
    }
}

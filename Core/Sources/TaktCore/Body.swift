import Foundation

/// Контур м’яза на фігурі 724 × 1448. Джерело й ліцензія: `Contour.license`.
public struct Contour {
    public enum Step { case move(Double, Double), line(Double, Double), curve(Double, Double, Double, Double, Double, Double), close }
    public let back: Bool
    public let name: String
    public let steps: [Step]
    /// Група м’язів застосунку або порожній рядок для голови, кистей і стоп.
    public var group: String {
        switch name {
        case "chest": return "Груди"
        case "obliques": return "Косі м’язи"
        case "abs": return "Прес"
        case "biceps": return "Біцепс"
        case "triceps": return "Трицепс"
        case "trapezius": return "Трапеції"
        case "deltoids": return back ? "Задні дельти" : "Плечі"
        case "adductors": return "Привідні м’язи"
        case "quadriceps": return "Квадрицепси"
        case "calves": return "Литки"
        case "forearm": return "Передпліччя"
        case "upper-back", "lower-back": return "Спина"
        case "gluteal": return "Сідниці"
        case "hamstring": return "Задня поверхня стегна"
        default: return ""
        }
    }
    public static let license: String = {
        guard let url = Bundle.module.url(forResource: "license", withExtension: "txt") else { return "" }
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }()
    public static let all: [Contour] = {
        guard let url = Bundle.module.url(forResource: "body", withExtension: "tsv"), let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.components(separatedBy: .newlines).compactMap { line in
            let a = line.components(separatedBy: "\t")
            guard a.count == 3 else { return nil }
            return Contour(back: a[0] == "back", name: a[1], steps: parse(a[2]))
        }
    }()
    static func parse(_ text: String) -> [Step] {
        let t = text.components(separatedBy: " ")
        var steps = [Step](), i = 0
        func n(_ k: Int) -> Double { t.indices.contains(i + k) ? Double(t[i + k]) ?? 0 : 0 }
        while i < t.count {
            switch t[i] {
            case "M": steps.append(.move(n(1), n(2))); i += 3
            case "L": steps.append(.line(n(1), n(2))); i += 3
            case "C": steps.append(.curve(n(1), n(2), n(3), n(4), n(5), n(6))); i += 7
            case "Z": steps.append(.close); i += 1
            default: i += 1
            }
        }
        return steps
    }
}

/// Ступінь м’яза за кількістю виконаних робочих підходів. Вага не враховується, пропуски нічого не знижують.
public enum Tier: Int, CaseIterable, Comparable {
    case none, bronze, silver, gold, emerald, diamond, legend
    public static func < (a: Tier, b: Tier) -> Bool { a.rawValue < b.rawValue }
    public var from: Int { [0, 1, 30, 90, 200, 400, 800][rawValue] }
    public var title: String { ["Без рівня", "Бронза", "Срібло", "Золото", "Смарагд", "Діамант", "Легенда"][rawValue] }
    public var next: Tier? { Tier(rawValue: rawValue + 1) }
    public init(sets: Int) { self = Tier.allCases.last { sets >= $0.from } ?? .none }
    /// Частка шляху до наступного ступеня.
    public func progress(_ sets: Int) -> Double {
        guard let next else { return 1 }
        return min(1, max(0, Double(sets - from) / Double(next.from - from)))
    }
    /// Ступінь відзнаки біля загального рівня.
    public init(level: Int) { self = level >= 15 ? .legend : level >= 11 ? .diamond : level >= 8 ? .emerald : level >= 5 ? .gold : level >= 3 ? .silver : .bronze }
}
public extension Journal {
    /// Робочі підходи за весь час для кожної основної групи м’язів.
    var muscleSets: [String: Int] {
        var r = [String: Int]()
        for s in history { for b in s.plan.blocks where b.ex.mode != .cardio { r[b.ex.muscle, default: 0] += b.working.count } }
        return r.filter { $0.value > 0 }
    }
}
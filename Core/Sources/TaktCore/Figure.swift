import Foundation

/// Схема руху в полі 100 × 100. Рядки ресурсу poses.tsv: ключ, напрям руху, обладнання, початок, кінець.
public struct Figure {
    public enum Kind: String { case gear = "g", handle = "p", body = "b", moving = "a", head = "h", weight = "w" }
    public struct Point { public let x, y: Double }
    public struct Stroke { public let kind: Kind; public let points: [Point]; public let radius: Double }
    public let gear, start, end: [Stroke]
    static func parse(_ text: String) -> [Stroke] {
        text.components(separatedBy: ";").compactMap { part in
            let a = part.components(separatedBy: " ")
            guard let kind = Kind(rawValue: a[0]) else { return nil }
            let points = a.dropFirst().compactMap { t -> Point? in
                let c = t.components(separatedBy: ",").compactMap(Double.init)
                return c.count == 2 ? Point(x: c[0], y: c[1]) : nil
            }
            return points.isEmpty ? nil : Stroke(kind: kind, points: points, radius: kind == .head ? 7.5 : Double(a.last ?? "") ?? 6)
        }
    }
    static let all: (id: [String: Figure], motion: [String: Figure]) = {
        guard let url = Bundle.module.url(forResource: "poses", withExtension: "tsv"), let text = try? String(contentsOf: url, encoding: .utf8) else { return ([:], [:]) }
        var id = [String: Figure](), motion = [String: Figure]()
        for line in text.components(separatedBy: .newlines) {
            let a = line.components(separatedBy: "\t")
            guard a.count == 5 else { continue }
            let f = Figure(gear: parse(a[2]), start: parse(a[3]), end: parse(a[4]))
            id[a[0]] = f
            if !a[1].isEmpty { motion[a[1]] = f }
        }
        return (id, motion)
    }()
}
public extension Figure {
    /// Проміжне положення між початком (0) і кінцем (1) руху. Якщо схеми різної будови, береться ближча.
    func blend(_ t: Double) -> [Stroke] {
        let same = start.count == end.count && zip(start, end).allSatisfy { $0.kind == $1.kind && $0.points.count == $1.points.count }
        guard same else { return t < 0.5 ? start : end }
        return zip(start, end).map { a, b in
            Stroke(kind: a.kind, points: zip(a.points, b.points).map { Point(x: $0.x + ($1.x - $0.x) * t, y: $0.y + ($1.y - $0.y) * t) }, radius: a.radius)
        }
    }
}
public extension Exercise {
    var figure: Figure? { Figure.all.id[id] ?? Figure.all.motion[motion] }
}

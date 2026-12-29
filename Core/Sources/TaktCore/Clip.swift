import Foundation

public extension Exercise {
    static let known = Set(all.map(\.id))
    /// Ключ 3D-показу. Власна вправа бере показ каталожної з тим самим рухом, спершу з тим самим обладнанням.
    var clip: String? {
        if Exercise.known.contains(id) { return id }
        guard !motion.isEmpty else { return nil }
        let near = Exercise.all.filter { $0.motion == motion && $0.muscle == muscle }
        return (near.first { $0.gear == gear } ?? near.first)?.id
    }
    /// Групи м’язів на схемі тіла: 3 для основних, 1 для допоміжних.
    var work: [String: Int] {
        let parts = ["Кардіо": ["Квадрицепси", "Литки", "Сідниці"], "Корпус": ["Прес", "Косі м’язи"], "Ноги": ["Задня поверхня стегна"], "Передні дельти": ["Плечі"], "Згиначі стегна": [], "Стопи": []]
        var r = [String: Int]()
        for name in secondary.components(separatedBy: ", ") { for m in parts[name] ?? [name] where !m.isEmpty { r[m] = 1 } }
        for m in parts[muscle] ?? [muscle] where !m.isEmpty { r[m] = 3 }
        return r
    }
}

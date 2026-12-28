#if DEBUG
import TaktCore
import Foundation

/// Вигадані дані для UI-тестів. У Release-збірку не входять.
struct Fixture: Storage {
    static func has(_ s: String) -> Bool { ProcessInfo.processInfo.arguments.contains(s) }
    func read() throws -> Journal {
        var j = Journal()
        if Self.has("-TaktLight") { j.theme = 2 }
        if Self.has("-TaktEmpty") { return j }
        func block(_ id: String, _ kg: String, _ reps: [Int], _ low: Int, _ high: Int, _ rest: Int, done: Bool) -> Block? {
            guard let e = Exercise.all.first(where: { $0.id == id }) else { return nil }
            return Block(e, reps.map { n in
                var r = Row()
                r.kg = kg; r.reps = String(done ? n : low); r.low = low; r.high = high; r.rest = rest
                if e.mode == .sides { r.right = r.reps; r.rightKG = r.kg }
                if done { r.done = true; r.good = true; r.effort = "RIR 2" }
                return r
            })
        }
        func plan(_ bench: [Int], done: Bool) -> Plan {
            Plan("Тестовий верх", [
                block("bench", "70", bench, 6, 8, 180, done: done), block("lat", "60", [10, 10], 8, 12, 150, done: done),
                block("one", "40", [11, 10], 10, 12, 150, done: done), block("lateral", "8", [16, 15], 15, 20, 90, done: done)
            ].compactMap { $0 })
        }
        var main = plan([6, 6, 6], done: false)
        main.day = weekday(.now)
        var legs = Plan("Тестові ноги", [block("hack", "80", [8, 8, 8], 6, 10, 180, done: false), block("calf", "60", [12, 12], 12, 18, 120, done: false)].compactMap { $0 })
        legs.day = weekday(shifted(.now, 2))
        j.install([main, legs])
        for (i, bench) in [[6, 6, 5], [7, 6, 6], [8, 7, 6], [8, 8, 6]].enumerated() {
            var a = Session(plan(bench, done: true), now: Date().addingTimeInterval(Double(i - 4) * 7 * 86400))
            a.plan = plan(bench, done: true); a.original = main; a.end = a.start.addingTimeInterval(3900 + Double(i) * 120)
            j.history.append(a)
        }
        j.readings = (0..<5).map { i in var r = Reading("Вага тіла, кг", 80 + Double(i) * 0.3); r.date = Date().addingTimeInterval(Double(i - 5) * 6 * 86400); return r }
        j.cards = ["Вага тіла, кг", "Обсяг за тиждень"]
        return j
    }
    func write(_ data: Journal, old: Journal?) throws {}
}
final class DemoKeys: Vault {
    func read() -> Token? { Token(access_token: "test", refresh_token: "test", expires_in: 3600) }
    func save(_ token: Token?) throws {}
}
extension Spotify {
    /// Підмінний транспорт із вигаданим треком. Мережа не використовується.
    static func demo() -> Spotify {
        var playing = true
        return Spotify(vault: DemoKeys()) { r in
            let path = r.url?.path ?? ""
            var body = "{}"
            if path.hasSuffix("/pause") { playing = false } else if path.hasSuffix("/play") { playing = true }
            else if path.hasSuffix("/playlists") { body = #"{"items":[{"id":"a","name":"Тестовий плейлист","uri":"spotify:playlist:a"},{"id":"b","name":"Дуже довга назва плейлиста для перевірки перенесення","uri":"spotify:playlist:b"}],"next":null}"# }
            else if path.hasSuffix("/devices") { body = #"{"devices":[{"id":"p","name":"Тестовий iPhone","is_restricted":false}]}"# }
            else if path.hasSuffix("/player") { body = #"{"device":{"id":"p","is_restricted":false},"is_playing":\#(playing),"progress_ms":61000,"item":{"name":"Тестовий трек","duration_ms":214000,"artists":[{"name":"Виконавець"}]}}"# }
            return (Data(body.utf8), HTTPURLResponse(url: r.url!, statusCode: r.httpMethod == "GET" ? 200 : 204, httpVersion: nil, headerFields: nil)!)
        }
    }
}
#endif
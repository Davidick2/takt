import Foundation

public struct Strong {
    public var sessions = [Session](), unknown = Set<String>(), errors = [String]()
    public let batch = UUID()
    /// Strong записує цілі числа як «8» або «8.0».
    static func whole(_ s: String) -> String {
        guard let n = number(s), n == n.rounded() else { return s }
        return String(Int(n))
    }
    static func parse(_ text: String, separator: Character) throws -> [[String]] {
        var result = [[String]](), row = [String](), value = "", quote = false
        let chars = Array(text.replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of:"\r",with:"\n"))
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == "\"" {
                if quote && i+1 < chars.count && chars[i+1] == "\"" { value.append(c); i += 1 }
                else { quote.toggle() }
            } else if !quote && (c == separator || c == "\n") {
                row.append(value); value = ""
                if c == "\n" { if row.count > 1 { result.append(row) }; row = [] }
            } else { value.append(c) }
            i += 1
        }
        guard !quote else { throw Failure.format }
        if !row.isEmpty { result.append(row+[value]) }
        return result
    }
    public init(_ data: Data, catalog: [Exercise], mapping: [String:Exercise] = [:], unit: String = "", equalSides: Bool = false) throws {
        guard var text = String(data:data,encoding:.utf8) else { throw Failure.format }
        if text.first == "\u{feff}" { text.removeFirst() }
        let first = String(text.prefix(while:{!$0.isNewline}))
        let sep = [Character(";"),",","\t"].max { x,y in first.filter{$0 == x}.count < first.filter{$0 == y}.count }!
        let table = try Self.parse(text,separator:sep)
        guard let h = table.first?.map({$0.lowercased().trimmingCharacters(in:.whitespaces)}), ["date","workout name","exercise name","reps"].allSatisfy(h.contains),
              let weight = h.first(where:{["weight","weight (kg)","weight (lbs)","weight (lb)","weight kg"].contains($0)}) else { throw Failure.format }
        let units = weight.contains("kg") ? "kg":(weight.contains("lb") ? "lb":unit)
        let f = DateFormatter(); f.locale = Locale(identifier:"en_US_POSIX"); f.isLenient = false
        var order = [String](), groups = [String:Session](), bad = Set<String>()
        for (i,r) in table.dropFirst().enumerated() {
            func get(_ key: String) -> String {
                guard let j = h.firstIndex(of:key),r.indices.contains(j) else { return "" }
                return r[j].trimmingCharacters(in:.whitespaces)
            }
            let date = get("date"), name = get("workout name"), title = get("exercise name")
            // «Workout #» у Strong зсувається після видалення занять, тому не є стійким ключем.
            let sourceID = get("workout id")
            // Службові рядки Strong із паузами й нотатками не є підходами.
            if ["rest timer","note"].contains(get("set order").lowercased()) { continue }
            let key = sourceID.isEmpty ? date+"|"+name:sourceID
            func fail(_ reason: String) { errors.append("Рядок \(i+2) · "+reason); bad.insert(key) }
            guard r.count == h.count, !name.isEmpty,!title.isEmpty else { fail("поля"); continue }
            if !get("timezone").isEmpty && TimeZone(identifier:get("timezone")) == nil { fail("часовий пояс"); continue }
            f.timeZone = TimeZone(identifier:get("timezone")) ?? .current
            f.dateFormat = date.count == 16 ? "yyyy-MM-dd HH:mm":"yyyy-MM-dd HH:mm:ss"
            guard let start = f.date(from:date),f.string(from:start) == date else { fail("потрібна дата РРРР-ММ-ДД і час"); continue }
            let matches = catalog.filter { e in [e.en,e.name,e.es].contains(where:{$0.localizedCaseInsensitiveCompare(title) == .orderedSame}) }
            guard let e = mapping[title] ?? (matches.count == 1 ? matches.first:nil) else { unknown.insert(title); bad.insert(key); continue }
            var row = Row()
            row.done = true; row.note = get("notes"); row.reps = Self.whole(get("reps")); row.effort = get("rpe").isEmpty ? "":"RPE "+get("rpe")
            if ["W","D","F"].contains(get("set order")) { row.kind = get("set order") }
            let raw = get(weight)
            if ![Mode.body,.time,.cardio].contains(e.mode) {
                guard ["kg","lb"].contains(units), let w = number(raw) else { fail("вкажіть одиниці або перевірте вагу"); continue }
                row.kg = units == "kg" ? raw:fmt(w*0.45359237)
            }
            if e.mode == .sides {
                row.right = Self.whole(get("right reps")); row.rightKG = get("right kg")
                if row.right.isEmpty && row.rightKG.isEmpty && equalSides {
                    row.right = row.reps; row.rightKG = row.kg
                }
            }
            if e.mode == .time || e.mode == .cardio {
                row.reps = Self.whole(get("seconds")); row.km = get("distance (km)")
                if row.km.isEmpty, let meters = number(get("distance (meters)")), meters > 0 { row.km = fmt(meters/1000) }
                if !get("distance").isEmpty && number(get("distance")) != 0 { fail("уточніть Distance (km)"); continue }
                row.speed = get("speed"); row.grade = get("incline")
            }
            guard row.valid(e.mode) else { fail("перевірте повтори, сторони або секунди"); continue }
            let duration = get("duration").isEmpty && !get("duration (sec)").isEmpty ? get("duration (sec)")+"s" : get("duration")
            var seconds = 0
            if !duration.isEmpty {
                let t = duration.replacingOccurrences(of:" ",with:"")
                if t.contains(":") {
                    let parts = t.components(separatedBy:":").compactMap(Int.init)
                    guard parts.count == 3,parts.allSatisfy({(0...59).contains($0)}) else { fail("тривалість");continue }
                    seconds = parts[0]*3600+parts[1]*60+parts[2]
                } else if t.range(of:"^(?:[0-9]{1,3}h)?(?:[0-9]{1,3}m)?(?:[0-9]{1,6}s)?$",options:.regularExpression) != nil {
                    var n = ""
                    for c in t { if c.isNumber { n.append(c) } else { seconds += (Int(n) ?? 0)*(c == "h" ? 3600:(c == "m" ? 60:1)); n = "" } }
                } else { fail("тривалість");continue }
            }
            var s = groups[key] ?? Session(Plan(name),now:start)
            guard s.start == start && s.plan.title == name else { fail("конфлікт ID");continue }
            if groups[key] == nil { order.append(key) }
            s.zone = f.timeZone.identifier; s.batch = batch; s.source = key; s.end = start.addingTimeInterval(Double(seconds)); s.note = get("workout notes")
            if s.plan.blocks.last?.ex.key != e.key { s.plan.blocks.append(Block(e,[])) }
            let j = s.plan.blocks.count-1
            s.plan.blocks[j].rows.append(row); s.original = s.plan; groups[key] = s
        }
        sessions = order.filter{!bad.contains($0)}.compactMap{groups[$0]}
    }
    public func newSessions(_ j: Journal) -> [Session] {
        let known = Set(j.history.compactMap(\.source)).union(j.history.map(\.id.uuidString))
        return sessions.filter{!known.contains($0.source ?? "")}
    }
}
public extension Journal {
    func csv() -> String {
        var out = ["Workout ID,Date,Workout Name,Duration,Exercise Name,Set Order,Weight (kg),Reps,Right kg,Right reps,Seconds,Distance (km),Speed,Incline,Notes,Workout Notes,Timezone"]
        for a in history {
            for b in a.plan.blocks {
                for (i,r) in b.rows.enumerated() {
                    let timed = [Mode.time,.cardio].contains(b.ex.mode)
                    let values = [a.source ?? a.id.uuidString,a.stamp("yyyy-MM-dd HH:mm:ss"),a.plan.title,"\(a.elapsed(.now))s",b.ex.name,r.kind == "S" ? String(i+1):r.kind,r.kg.replacingOccurrences(of:",",with:"."),timed ? "":r.reps,r.rightKG.replacingOccurrences(of:",",with:"."),r.right,timed ? r.reps:"",r.km,r.speed,r.grade,r.note,a.note,a.zone]
                    out.append(values.map { v in
                        let safe = "=+-@\t\r".contains(v.first ?? " ") ? "'"+v:v
                        return "\""+safe.replacingOccurrences(of:"\"",with:"\"\"")+"\""
                    }.joined(separator:","))
                }
            }
        }
        return out.joined(separator:"\r\n")
    }
}

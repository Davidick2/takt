import XCTest
@testable import TaktCore

final class CoreTests: XCTestCase {
    let now = Date(timeIntervalSince1970:1000000)
    func ex(_ id: String) -> Exercise { Exercise.all.first{$0.id == id}! }
    func bench(_ last: Int) -> Block {
        Block(ex("bench"),[8,8,last].map { n in
            var r = Row(); r.kg = "70"; r.reps = String(n); r.low = 6; r.high = 8; r.rest = 180; r.good = true; r.effort = "RIR 2"; r.done = true; return r
        })
    }
    func testResource() throws {
        XCTAssertGreaterThanOrEqual(Exercise.all.count,100)
        for q in ["жим лежачи","bench press","press banca"] { XCTAssertTrue(ex("bench").matches(q)) }
        let url = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Private/Days.takt")
        guard FileManager.default.fileExists(atPath:url.path) else { throw XCTSkip("Без приватного плану") }
        var plans = try personal(Data(contentsOf:url))
        var db = Journal(); db.install(plans); db.plans[0].title = "Зміна"; db.install(plans)
        XCTAssertEqual(db.plans[0].title,"Зміна"); XCTAssertTrue(db.history.isEmpty)
        XCTAssertEqual(db.plans.map(\.count),[26,23,28])
        XCTAssertEqual(plans.flatMap(\.blocks).filter{$0.ex.muscle == "Груди"}.flatMap(\.rows).count,10)
        plans[0].blocks[1].rows.removeLast(); plans[2].blocks.removeAll{$0.ex.id == "wrist"}
        XCTAssertEqual(plans.map(\.count),[25,23,26])
    }
    func testMigration() throws {
        let v1 = Data(#"{"version":1,"plans":[],"history":[]}"#.utf8)
        XCTAssertEqual(try Journal.restore(v1).version,2)
        XCTAssertThrowsError(try Journal.restore(Data("{}".utf8)))
    }
    func testProgress() throws {
        let b = bench(6)
        XCTAssertEqual(b.volume,1540); XCTAssertEqual(bench(7).volume-b.volume,70)
        XCTAssertEqual(b.suggestion(step:2.5)?.map(\.reps),["8","8","7"])
        XCTAssertEqual(bench(8).suggestion(step:2.5)?.first?.kg,"72.5")
        var w = b.rows[0]; w.kind = "W"
        var next = bench(7); next.rows.insert(w,at:0)
        XCTAssertEqual(next.previous(3,in:b)?.reps,"6"); XCTAssertEqual(next.volume,1610)
        next.rows[3].reps = "6"; XCTAssertEqual(next.volume,1540)
        XCTAssertEqual(number("87,6"),number("87.6"))
        w.kind = "S"; w.kg = "26"; w.reps = "10"; w.rightKG = "25"; w.right = "8"
        XCTAssertEqual(w.volume(.pair),520); XCTAssertEqual(w.volume(.sides),460)
        for m in [Mode.body,.cardio,.time] { XCTAssertEqual(w.volume(m),0) }
        XCTAssertEqual(plates(20,stock:[20:4,10:2,5:2,2.5:2,1.25:2])[125000],[20,20,10,2.5])
        XCTAssertNil(plates(20,stock:[20:1])[60000])
    }
    func testClockAndRecovery() throws {
        var a = Session(Plan("A",[bench(6)]),now:now)
        try a.check(0,0,now:now); try a.check(0,0,now:now)
        XCTAssertEqual(a.volume,560); XCTAssertEqual(a.left(now),180)
        a.adjust(30,now:now+40)
        var j = Journal(); j.active = a
        var restored = try XCTUnwrap(Journal.restore(JSONEncoder().encode(j)).active)
        XCTAssertEqual(restored.left(now+90),120)
        restored.toggle(now+90); XCTAssertEqual(restored.left(now+300),120)
        restored.toggle(now+300); XCTAssertEqual(restored.left(now+310),110)
        restored.undo(restored.last!); XCTAssertNil(restored.deadline); XCTAssertEqual(restored.volume,0)
        XCTAssertThrowsError(try restored.finished(now+320))
    }
    func testReplacementAndSync() throws {
        var b = bench(6); b.group = "A"
        var alt = bench(6); alt.ex = ex("row"); alt.group = "A"
        let p = Plan("A",[b,alt])
        var a = Session(p,now:now)
        try a.check(0,0,now:now)
        XCTAssertNil(a.deadline); XCTAssertEqual(a.index,1)
        try a.check(1,0,now:now); XCTAssertEqual(a.left(now),180)
        a.replace(0,with:ex("fly"),previous:nil)
        XCTAssertEqual(a.plan.blocks[0].working.count,1); XCTAssertEqual(a.plan.blocks[1].rows.first?.kg,"")
        XCTAssertEqual(Session(p).plan.blocks.count,2)
        var j = Journal(); let e = Event(a,base:nil)
        try j.receive(e); try j.receive(e); XCTAssertEqual(j.applied.count,1)
        let done = Event(try a.finished(now+30),base:a.revision,finish:true)
        try j.receive(done); try j.receive(done); XCTAssertEqual(j.history.count,1)
        try j.receive(Event(a,base:nil)); XCTAssertEqual(j.conflicts.count,1)
        j.history.removeAll(); XCTAssertEqual(j.past(b.ex).count,0)
    }
    func testCSV() throws {
        let line = "2026-12-01 10:00:00;\"A; B\";Bench Press (Barbell);87,6;8"
        let text = "\u{feff}Date;Workout Name;Exercise Name;Weight (kg);Reps\r\n"+line+"\r\n"+line+"\r\n01/02/03;X;Bench Press (Barbell);70;6"
        let parsed = try Strong(Data(text.utf8),catalog:Exercise.all)
        XCTAssertEqual(parsed.errors.count,1); XCTAssertEqual(parsed.sessions.count,1)
        XCTAssertEqual(parsed.sessions.first?.plan.blocks.first?.rows.count,2)
        var j = Journal(); j.history = parsed.newSessions(j)
        let again = try Strong(Data(text.utf8),catalog:Exercise.all)
        XCTAssertTrue(again.newSessions(j).isEmpty)
        XCTAssertEqual(try Journal.restore(JSONEncoder().encode(j)).csv(),j.csv())
        j.history.removeAll{$0.batch == parsed.batch}; XCTAssertTrue(j.history.isEmpty)
    }
    func testCompareAndRecords() throws {
        func session(_ last: Int, _ day: Double, extra: Block? = nil) -> Session {
            var s = Session(Plan("A"),now:now+day*86400)
            s.plan.blocks = [extra,bench(last)].compactMap{$0}; s.end = s.start+3600
            return s
        }
        var j = Journal(), warm = Row(), walk = Row()
        warm.kind = "W"; warm.kg = "40"; warm.reps = "10"; warm.done = true
        walk.reps = "1200"; walk.done = true
        var next = session(7,7,extra:Block(ex("walk"),[walk]))
        next.plan.blocks[1].rows.insert(warm,at:0)
        j.history = [next,session(6,0)]
        let d = j.compare(next)
        XCTAssertEqual(d.volume,70); XCTAssertEqual(d.reps,1); XCTAssertEqual(d.matched,1)
        XCTAssertNil(recordBook(j.history)[j.history[1].id])
        XCTAssertEqual(recordBook(j.history)[next.id]?.map(\.kind),[.volume])
        j.history[0].plan.blocks[1].rows[3].reps = "6"
        XCTAssertEqual(j.compare(j.history[0]).volume,0); XCTAssertTrue(recordBook(j.history).isEmpty)
        j.history.removeLast()
        XCTAssertEqual(j.compare(j.history[0]).matched,0)
    }
    func testSidesAndEstimate() {
        var r = Row(); r.kg = "45"; r.reps = "10"; r.rightKG = "45"; r.right = "9"; r.done = true
        XCTAssertEqual(Block(ex("one"),[r]).reps,19); XCTAssertEqual(Block(ex("one"),[r]).volume,855)
        r.kg = "100"; r.reps = "1"; XCTAssertEqual(r.estimate,100)
        r.reps = "6"; XCTAssertEqual(r.estimate!,120,accuracy:0.001)
        r.reps = "11"; XCTAssertNil(r.estimate)
    }
    func testOrderAndLinks() throws {
        var a = Session(Plan("A",[bench(6),Block(ex("fly")),Block(ex("lat"))]),now:now)
        a.postpone(0)
        XCTAssertEqual(a.plan.blocks.map(\.ex.id),["fly","lat","bench"]); XCTAssertEqual(a.plan.blocks[2].rows[0].kg,"70")
        XCTAssertEqual(a.original.blocks.map(\.ex.id),["bench","fly","lat"])
        a.link(0); XCTAssertEqual(a.plan.blocks.map(\.group),["A","A",""])
        a.link(1); XCTAssertEqual(a.plan.blocks.map(\.group),["A","A","A"])
        XCTAssertThrowsError(try a.check(0,0,now:now))
        a.replace(2,with:ex("inclb"),previous:nil)
        XCTAssertEqual(a.plan.blocks[2].rows.map(\.rest),[180,180,180]); XCTAssertEqual(a.plan.blocks[2].rows.map(\.kg),["","",""])
        a.toggle(now); XCTAssertThrowsError(try a.check(2,0,now:now))
    }
    func testStrongRealExport() throws {
        let text = """
        "Workout #";"Date";"Workout Name";"Duration (sec)";"Exercise Name";"Set Order";"Weight (kg)";"Reps";"RPE";"Distance (meters)";"Seconds";"Notes";"Workout Notes"
        "7";"2026-12-01 18:30:00";"Верх";"3600";"Bench Press (Barbell)";"W";"40.0";"10.0";"";"";"0.0";"";""
        "7";"2026-12-01 18:30:00";"Верх";"3600";"Bench Press (Barbell)";"1";"70.0";"8.0";"8";"";"0.0";"";""
        "7";"2026-12-01 18:30:00";"Верх";"3600";"Bench Press (Barbell)";"Rest Timer";"";"";"";"";"180.0";"";""
        "7";"2026-12-01 18:30:00";"Верх";"3600";"Bench Press (Barbell)";"2";"70.0";"8.0";"";"";"0.0";"";""
        """
        let first = try Strong(Data(text.utf8),catalog:Exercise.all)
        XCTAssertEqual(first.errors,[]); XCTAssertEqual(first.sessions.count,1)
        let s = try XCTUnwrap(first.sessions.first)
        XCTAssertEqual(s.volume,1120); XCTAssertEqual(s.elapsed(now),3600); XCTAssertEqual(s.plan.blocks[0].rows.map(\.kind),["W","S","S"])
        var j = Journal(); j.history = first.sessions
        let moved = text.replacingOccurrences(of:"\"7\";",with:"\"6\";")
        XCTAssertTrue(try Strong(Data(moved.utf8),catalog:Exercise.all).newSessions(j).isEmpty)
        // Власний CSV після повторного імпорту теж не створює дублів.
        XCTAssertTrue(try Strong(Data(j.csv().utf8),catalog:Exercise.all).newSessions(j).isEmpty)
    }
    func testResources() {
        for e in Exercise.all {
            XCTAssertGreaterThanOrEqual(e.guide.steps.count,3,e.id); XCTAssertFalse(e.guide.mistakes.isEmpty,e.id)
            XCTAssertNotNil(e.figure,e.id)
        }
    }
    func testStreakSkipsUnfinishedWeek() {
        var c = Calendar(identifier:.gregorian); c.firstWeekday = 2; c.timeZone = .current
        var j = Journal(); j.goal = 1
        for k in 1...3 { var s = Session(Plan("A"),now:now-Double(k)*7*86400); s.end = s.start; j.history.append(s) }
        XCTAssertEqual(j.streak(now:now,calendar:c),3)
        j.history.remove(at:1); XCTAssertEqual(j.streak(now:now,calendar:c),1)
    }
    func testVariants() throws {
        let text = "?name|Ім’я\n?bench|2|Назва|Опис|72,5|5||60 90\n?lat|2|Назва|Опис|||0|\nсміття"
        let v = Variant.read(Data(text.utf8))
        XCTAssertEqual(v.name,"Ім’я"); XCTAssertEqual(v.list.count,2)
        let b = try XCTUnwrap(v.list[0].apply(bench(6)))
        XCTAssertEqual(b.rows.map(\.kg),["72,5","72,5","72,5"]); XCTAssertEqual(b.rows.map(\.rest),[60,90,180]); XCTAssertEqual(b.rows[0].low,5)
        XCTAssertNil(v.list[1].apply(bench(6)))
    }
}

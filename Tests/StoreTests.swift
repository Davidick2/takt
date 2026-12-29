import XCTest
import TaktCore
@testable import Takt

final class StoreTests: XCTestCase {
    var folder = URL.temporaryDirectory
    override func setUp() { folder = URL.temporaryDirectory.appending(path: UUID().uuidString) }
    override func tearDown() { try? FileManager.default.removeItem(at: folder) }
    /// Кожна вправа каталогу має 3D-кадр і відео в збірці.
    func testEveryExerciseHasShow() {
        for e in Exercise.all { XCTAssertNotNil(Moves.image(e), e.id); XCTAssertNotNil(Moves.movie(e), e.id) }
    }
    var plan: Plan {
        var r = Row(); r.kg = "87,6"; r.reps = "8"; r.rest = 180
        return Plan("Тест", [Block(Exercise.all[0], [r, r.fresh()])])
    }
    @MainActor func testCleanStartAndRecovery() throws {
        let s = Store(Disk(folder: folder))
        XCTAssertTrue(s.db.history.isEmpty); XCTAssertNil(s.db.active); XCTAssertFalse(s.locked)
        s.start(plan)
        s.change { try $0.check(0, 0, now: .now) }
        let id = s.db.active?.id
        s.start(plan)
        XCTAssertEqual(s.db.active?.id, id, "Другий запуск не створює паралельного тренування")
        let again = Store(Disk(folder: folder))
        XCTAssertEqual(again.db.active?.id, id)
        XCTAssertEqual(again.db.active?.plan.blocks[0].rows[0].kg, "87,6")
        XCTAssertGreaterThan(again.db.active?.left(.now) ?? 0, 170)
        again.close()
        XCTAssertNil(again.db.active); XCTAssertEqual(again.db.history.count, 1)
        let last = Store(Disk(folder: folder))
        XCTAssertNil(last.db.active); XCTAssertEqual(last.db.history.first?.volume ?? 0, 700.8, accuracy: 0.0001)
    }
    @MainActor func testStaleDraftIsIgnored() throws {
        let disk = Disk(folder: folder), s = Store(disk)
        s.start(plan); s.change { try $0.check(0, 0, now: .now) }
        let draft = try Data(contentsOf: disk.draft)
        s.close()
        try draft.write(to: disk.draft)
        XCTAssertNil(try disk.read().active); XCTAssertEqual(try disk.read().history.count, 1)
    }
    @MainActor func testBrokenJournalIsNotOverwritten() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let disk = Disk(folder: folder)
        try Data("не json".utf8).write(to: disk.path)
        let s = Store(disk)
        XCTAssertTrue(s.locked)
        s.start(plan)
        XCTAssertNil(s.db.active); XCTAssertEqual(try Data(contentsOf: disk.path), Data("не json".utf8))
    }
    @MainActor func testSpotifyClientID() {
        XCTAssertTrue(Spotify.valid("0123456789abcdef0123456789abcdef")); XCTAssertFalse(Spotify.valid("секрет"))
    }
}
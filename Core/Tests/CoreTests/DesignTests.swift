import XCTest
@testable import TaktCore

final class DesignTests: XCTestCase {
    func testLevels() {
        XCTAssertEqual([0, 2, 3, 6, 7, 12].map { Level($0).number }, [1, 1, 2, 2, 3, 4])
        for n in 0..<400 { let l = Level(n); XCTAssertTrue(l.from <= n && n < l.to) }
    }
    func testTiersNeverSkip() {
        XCTAssertEqual([0, 1, 29, 30, 90, 200, 400, 800, 5000].map { Tier(sets: $0) }, [.none, .bronze, .bronze, .silver, .gold, .emerald, .diamond, .legend, .legend])
        XCTAssertEqual(Tier.silver.progress(60), 0.5, accuracy: 0.001); XCTAssertEqual(Tier.legend.progress(9000), 1)
    }
    func testBodyCoversCatalog() {
        XCTAssertEqual(Contour.all.count, 159)
        XCTAssertTrue(Contour.all.allSatisfy { !$0.steps.isEmpty }); XCTAssertTrue(Contour.license.contains("MIT License"))
        let known = Set(Contour.all.map(\.group))
        for m in Set(Exercise.all.filter { $0.mode != .cardio }.map(\.muscle)) { XCTAssertTrue(known.contains(m), m) }
    }
    /// Власна вправа показує каталожну з тим самим рухом, без руху показу немає.
    func testClipOfCustomExercise() throws {
        var e = try XCTUnwrap(Exercise.all.first { $0.id == "bench" })
        e.id = UUID().uuidString
        XCTAssertEqual(e.clip, "bench")
        e.motion = "Невідомий рух"; XCTAssertNil(e.clip)
        e.motion = ""; XCTAssertNil(e.clip)
    }
    /// Давній запис отримує м’язи з чинного каталогу, власна вправа зберігає свої.
    func testSavedExerciseTakesCurrentMuscles() throws {
        var e = try XCTUnwrap(Exercise.all.first { $0.id == "back" })
        let now = e.muscle
        e.muscle = "Застаріле"; e.secondary = "Застаріле"
        let restored = try JSONDecoder().decode(Exercise.self, from: JSONEncoder().encode(e))
        XCTAssertEqual(restored, Exercise.all.first { $0.id == "back" }); XCTAssertEqual(restored.muscle, now)
        e.id = UUID().uuidString
        XCTAssertEqual(try JSONDecoder().decode(Exercise.self, from: JSONEncoder().encode(e)), e)
    }
    /// Допоміжних груп буває кілька, кожна має бути на схемі.
    func testEverySecondaryMuscleIsShown() throws {
        let lat = try XCTUnwrap(Exercise.all.first { $0.id == "lat" })
        XCTAssertEqual(lat.work["Спина"], 3); XCTAssertEqual(lat.work["Біцепс"], 1)
        let press = try XCTUnwrap(Exercise.all.first { $0.id == "bench" })
        XCTAssertEqual(press.work["Плечі"], 1); XCTAssertEqual(press.work["Трицепс"], 1)
    }
    func testWorkIsOnBody() {
        let known = Set(Contour.all.map(\.group))
        for e in Exercise.all { XCTAssertTrue(e.work.values.contains(3), e.id); for m in e.work.keys { XCTAssertTrue(known.contains(m), e.id + " " + m) } }
    }
}

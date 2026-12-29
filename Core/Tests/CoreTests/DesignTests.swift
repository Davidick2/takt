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
    func testWorkIsOnBody() {
        let known = Set(Contour.all.map(\.group))
        for e in Exercise.all { XCTAssertTrue(e.work.values.contains(3), e.id); for m in e.work.keys { XCTAssertTrue(known.contains(m), e.id + " " + m) } }
    }
}

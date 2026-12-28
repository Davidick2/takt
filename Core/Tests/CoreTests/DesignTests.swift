import XCTest
@testable import TaktCore

final class DesignTests: XCTestCase {
    func testLevels() {
        XCTAssertEqual([0, 2, 3, 6, 7, 12].map { Level($0).number }, [1, 1, 2, 2, 3, 4])
        for n in 0..<400 { let l = Level(n); XCTAssertTrue(l.from <= n && n < l.to) }
    }
    func testBlendKeepsEnds() throws {
        let f = try XCTUnwrap(Exercise.all.first { $0.id == "bench" }?.figure)
        XCTAssertEqual(f.blend(0).flatMap(\.points).map(\.y), f.start.flatMap(\.points).map(\.y))
        XCTAssertEqual(f.blend(1).flatMap(\.points).map(\.y), f.end.flatMap(\.points).map(\.y))
        for e in Exercise.all { if let f = e.figure { XCTAssertFalse(f.blend(0.5).isEmpty, e.id) } }
    }
}

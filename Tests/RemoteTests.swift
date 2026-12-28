import XCTest
import Foundation
@testable import Takt

final class FakeKeys: Vault {
    var value: Token? = Token(access_token:"old",refresh_token:"refresh",expires_in:3600)
    func read() -> Token? { value }
    func save(_ token: Token?) throws { value = token }
}
final class Wire {
    var log = [URLRequest]()
    var replies: [(Int,String)] = []
    func data(_ request: URLRequest) async throws -> (Data,HTTPURLResponse) {
        log.append(request)
        guard !replies.isEmpty else { throw URLError(.notConnectedToInternet) }
        let (status,json) = replies.removeFirst()
        return (Data(json.utf8),HTTPURLResponse(url:request.url!,statusCode:status,httpVersion:nil,headerFields:["Retry-After":"120"])!)
    }
}
final class RemoteTests: XCTestCase {
    @MainActor func testCallback() throws {
        XCTAssertThrowsError(try Spotify.code(nil,state:"a"))
        let u = URL(string:Spotify.uri+"?state=a&code=ok")
        XCTAssertThrowsError(try Spotify.code(u,state:"b"))
        XCTAssertEqual(try Spotify.code(u,state:"a"),"ok")
        XCTAssertThrowsError(try Spotify.code(URL(string:"ua.takt.journal.connect://fake?state=a&code=ok"),state:"a"))
    }
    @MainActor func testPlayback() async throws {
        let wire = Wire(), keys = FakeKeys()
        let m = Spotify(vault:keys,transport:wire.data)
        m.devices = [Device(id:"a",name:"a",restricted:false)]; m.selected = "a"
        wire.replies = [(401,""),(200,#"{"access_token":"new","expires_in":3600}"#),(204,""),(204,"")]
        try await m.command("play","spotify:playlist:1")
        XCTAssertEqual(wire.log.map(\.httpMethod),["PUT","POST","PUT","GET"])
        XCTAssertTrue(wire.log[2].url!.path.hasSuffix("/player/play"))
        let body = try JSONSerialization.jsonObject(with:wire.log[2].httpBody!) as? [String:String]
        XCTAssertEqual(body?["context_uri"],"spotify:playlist:1")
        XCTAssertEqual(keys.value?.refresh_token,"refresh"); XCTAssertEqual(m.title,"")
        m.disconnect(); XCTAssertNil(keys.value); XCTAssertFalse(m.connected)
    }
    @MainActor func testErrors() async throws {
        let w = Wire(), keys = FakeKeys(), id = "x"
        let m = Spotify(vault:keys,transport:w.data)
        m.devices = [Device(id:id,name:id,restricted:true)]; m.selected = id
        do { try await m.command("next"); XCTFail() } catch { XCTAssertEqual(error as? RemoteError,.blocked) }
        XCTAssertTrue(w.log.isEmpty)
        do { try await m.read(); XCTFail() } catch { XCTAssertTrue(error is URLError) }
        w.replies = [(403,""),(404,""),(200,#"{"devices":[]}"#),(429,#"{"error":{"reason":"QUOTA_EXCEEDED"}}"#)]
        for code in [RemoteError.denied,.missing,.limit,.limit] {
            do { try await m.read(); XCTFail() } catch { XCTAssertEqual(error as? RemoteError,code) }
        }
        XCTAssertTrue(m.quota); XCTAssertNotNil(m.retry); XCTAssertEqual(w.log.count,5)
    }
    @MainActor func testInvalidGrant() async throws {
        let w = Wire(),keys = FakeKeys()
        let m = Spotify(vault:keys,transport:w.data)
        w.replies = [(401,""),(400,#"{"error":"invalid_grant"}"#)]
        do { try await m.read(); XCTFail() } catch { XCTAssertFalse(m.connected); XCTAssertNil(keys.value) }
    }
}

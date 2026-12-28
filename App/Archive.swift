import Foundation
import TaktCore

struct Archive: Codable {
    var version: Int
    var journal: Journal
    var files: [String:Data]
    static func file(_ id: String) -> URL {
        URL.documentsDirectory.appending(path:"media-"+Data(id.utf8).base64EncodedString().replacingOccurrences(of:"/",with:"_"))
    }
    static func export(_ db: Journal) throws -> Data {
        var media = [String:Data]()
        for e in Exercise.all + db.custom {
            let path = file(e.id)
            if FileManager.default.fileExists(atPath:path.path) { media[e.id] = try Data(contentsOf:path) }
        }
        return try JSONEncoder().encode(Archive(version:1,journal:db,files:media))
    }
    static func decode(_ raw: Data) throws -> (Journal,[String:Data]) {
        if let a = try? JSONDecoder().decode(Self.self,from:raw) {
            let ids = Set((Exercise.all+a.journal.custom).map(\.id))
            guard a.version == 1, a.files.keys.allSatisfy({ids.contains($0) && $0.utf8.count < 150}) else { throw Failure.format }
            return (try Journal.restore(JSONEncoder().encode(a.journal)),a.files)
        }
        return (try Journal.restore(raw),[:])
    }
    @MainActor static func apply(_ data: [String:Data],journal: Journal,store: Store) throws {
        var saved = [URL:Data](), created = [URL]()
        do {
            for (id,d) in data {
                let path = file(id)
                if FileManager.default.fileExists(atPath:path.path) { saved[path] = try Data(contentsOf:path) }
                else { created.append(path) }
                try d.write(to:path,options:.atomic)
            }
            store.errorText = ""
            store.db = journal
            if !store.errorText.isEmpty { throw Failure.format }
        } catch {
            for path in created { try? FileManager.default.removeItem(at:path) }
            for (path,d) in saved { try? d.write(to:path,options:.atomic) }
            throw error
        }
    }
}

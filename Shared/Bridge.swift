import Foundation
import WatchConnectivity
import TaktCore

struct Snapshot: Codable {
    func packed() throws -> Data {
        let data = try JSONEncoder().encode(self)
        return try (data as NSData).compressed(using:.lzfse) as Data
    }
    static func unpack(_ data: Data) throws -> Snapshot {
        let raw = try (data as NSData).decompressed(using:.lzfse) as Data
        return try JSONDecoder().decode(Snapshot.self,from:raw)
    }
    var plans: [Plan], active: Session?, previous: [String:Block], ack: Set<UUID>, steps: [String:Double]
    init(_ j: Journal) {
        plans = j.plans.filter{!$0.archived}; active = j.active; ack = j.applied; steps = j.steps
        previous = [:]
        for s in j.history.sorted(by:{$0.start > $1.start}) {
            for b in s.plan.blocks where previous[b.ex.key] == nil { previous[b.ex.key] = b }
        }
    }
}
final class Bridge: NSObject, WCSessionDelegate {
    var onData: ((Data)->Void)?, ready: (()->Void)?
    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self; WCSession.default.activate()
    }
    var available: Bool { reason.isEmpty }
    /// Порожній рядок означає, що передавання можливе.
    var reason: String {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return "Без годинника" }
        #if os(iOS)
        let wc = WCSession.default
        if !wc.isPaired { return "Годинник не підключено" }
        if !wc.isWatchAppInstalled { return "Такт не встановлено на годиннику" }
        #endif
        return ""
    }
    func publish(_ data: Data) -> String {
        guard available else { return reason }
        let wc = WCSession.default
        #if os(iOS)
        do { try wc.updateApplicationContext(["snapshot":data]) } catch { return "Не вдалося передати стан" }
        #else
        if !wc.outstandingUserInfoTransfers.contains(where:{$0.userInfo["event"] as? Data == data}) {
            wc.transferUserInfo(["event":data])
        }
        #endif
        return wc.isReachable ? "На зв’язку":"Очікування зв’язку"
    }
    func session(_ session: WCSession,activationDidCompleteWith activationState: WCSessionActivationState,error: Error?) {
        let data = session.receivedApplicationContext["snapshot"] as? Data
        DispatchQueue.main.async { if let data { self.onData?(data) }; self.ready?() }
    }
    func sessionReachabilityDidChange(_ session: WCSession) { DispatchQueue.main.async { self.ready?() } }
    func session(_ session: WCSession,didReceiveUserInfo userInfo: [String:Any]) {
        if let d = userInfo["event"] as? Data { DispatchQueue.main.async { self.onData?(d) } }
    }
    func session(_ session: WCSession,didReceiveApplicationContext context: [String:Any]) {
        if let d = context["snapshot"] as? Data { DispatchQueue.main.async { self.onData?(d) } }
    }
    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    func sessionWatchStateDidChange(_ session: WCSession) { DispatchQueue.main.async { self.ready?() } }
    #endif
}

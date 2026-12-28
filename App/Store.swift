import SwiftUI
import TaktCore
import UserNotifications
import AudioToolbox
import AVFoundation
import ActivityKit
import HealthKit

protocol Storage {
    func read() throws -> Journal
    func write(_ data: Journal, old: Journal?) throws
}
struct Disk: Storage {
    var folder = URL.applicationSupportDirectory
    var path: URL { folder.appending(path:"journal.json") }
    /// Активне тренування лежить окремо, щоб кожна зміна поля не переписувала весь журнал.
    var draft: URL { folder.appending(path:"active.json") }
    func read() throws -> Journal {
        let files = FileManager.default
        var j = files.fileExists(atPath:path.path) ? try Journal.restore(Data(contentsOf:path)) : Journal()
        if files.fileExists(atPath:draft.path) {
            do {
                var probe = Journal()
                probe.active = try JSONDecoder().decode(Session.self,from:Data(contentsOf:draft))
                j.active = try Journal.restore(JSONEncoder().encode(probe)).active
            } catch {
                let broken = folder.appending(path:"active-broken-\(Int(Date().timeIntervalSince1970)).json")
                try? files.moveItem(at:draft,to:broken)
            }
        }
        if let a = j.active, j.closed.contains(a.id) || j.history.contains(where:{$0.id == a.id}) { j.active = nil }
        return j
    }
    func write(_ data: Journal, old: Journal?) throws {
        let files = FileManager.default, options: Data.WritingOptions = [.atomic,.completeFileProtectionUntilFirstUserAuthentication]
        try files.createDirectory(at:folder,withIntermediateDirectories:true)
        var base = data, prior = old
        base.active = nil; prior?.active = nil
        // Спершу журнал, потім чернетка. Після збою між ними read() відкине вже закрите заняття.
        if prior != base || !files.fileExists(atPath:path.path) { try JSONEncoder().encode(base).write(to:path,options:options) }
        if let a = data.active { try JSONEncoder().encode(a).write(to:draft,options:options) }
        else if files.fileExists(atPath:draft.path) { try files.removeItem(at:draft) }
    }
}
@MainActor final class Store: ObservableObject {
    @Published var db = Journal() {
        didSet {
            guard !rolling else { return }
            if var a = db.active, !remote, a != oldValue.active, a.revision == oldValue.active?.revision {
                a.revision = UUID(); db.active = a
            }
            do {
                guard !locked else { throw Failure.format }
                try disk.write(db,old:fresh ? nil:oldValue)
                fresh = false
                if oldValue.history != db.history { book = recordBook(db.history) }
                if oldValue.active != db.active || db.signal != oldValue.signal || db.alerts != oldValue.alerts { effects() }
                if oldValue.active != db.active || oldValue.plans != db.plans || oldValue.applied != db.applied || oldValue.history != db.history { publish() }
            } catch {
                rolling = true; db = oldValue; rolling = false; errorText = "Запис не збережено. " + error.localizedDescription
            }
        }
    }
    @Published var errorText = ""
    @Published var show = false
    @Published var summary: Session?
    @Published var setup = false
    @Published var importFile = false
    @Published var tab = 0
    @Published var sync = "Без годинника"
    @Published var metrics = ""
    /// Рекорди за заняттями. Перераховуються після кожної зміни історії.
    @Published private(set) var book = [UUID:[Record]]()
    private var fresh = false, publishing: Task<Void,Never>?
    var lastNotice: String?
    var rolling = false, locked = false, remote = false
    let disk: Storage, bridge = Bridge(), health = HKHealthStore()
    let mirror = Mirror()
    var scheduled: Date?, liveJob: Task<Void,Never>?
    init(_ disk: Storage = Disk()) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-TaktUITest") {
            self.disk = Fixture()
            db = (try? self.disk.read()) ?? Journal()
            book = recordBook(db.history)
            return
        }
        #endif
        self.disk = disk
        do { db = try disk.read() } catch { locked = true; fresh = true; errorText = "Журнал захищено від перезапису. Відновіть JSON-копію." }
        book = recordBook(db.history)
        bridge.onData = { [weak self] data in self?.accept(data) }
        bridge.ready = { [weak self] in self?.publish() }
        mirror.receive = bridge.onData
        mirror.listen()
        bridge.start()
        Task { effects() }
    }
    var catalog: [Exercise] { db.custom + Exercise.all }
    func start(_ p: Plan, warm: Int = 0) {
        if db.active == nil {
            var a = Session(p)
            if db.tips {
                for i in a.plan.blocks.indices {
                    let b = a.plan.blocks[i]
                    guard let prior = db.past(b.ex).first,
                          let advice = prior.suggestion(step:db.step(b.ex),weights:db.available(b.ex)) else { continue }
                    var n = 0
                    for k in b.rows.indices where b.rows[k].kind != "W" {
                        defer { n += 1 }
                        guard advice.indices.contains(n),number(b.rows[k].kg) == number(advice[n].kg),
                              b.rows[k].low == advice[n].low,b.rows[k].high == advice[n].high,
                              b.rows[k].reps == String(b.rows[k].low) else { continue }
                        a.plan.blocks[i].rows[k].reps = advice[n].reps
                    }
                }
            }
            if warm > 0 { a.adjust(warm,now:.now) }
            db.active = a
        }
        show = db.active != nil
    }
    func change(_ edit: (inout Session) throws -> Void) {
        guard var a = db.active else { return }
        do { try edit(&a); db.active = a } catch { errorText = error.localizedDescription }
    }
    func close(discard: Bool = false) {
        guard let a = db.active else { return }
        do {
            let saved = discard ? nil : try a.finished(.now)
            var j = db; j.active = nil; j.closed.insert(a.id)
            if let saved { j.history.insert(saved,at:0) }
            db = j
            if db.active == nil {
                show = false
                if let saved { complete(saved) }
            }
        } catch { errorText = error.localizedDescription }
    }
    func complete(_ s: Session) {
        metrics = ""
        Task {
            try? await Task.sleep(for:.milliseconds(650))
            summary = s
        }
        if db.health { Task { await record(s) } }
    }
    func publish() {
        #if DEBUG
        if disk is Fixture { return }
        #endif
        // Коротка затримка збирає швидкий набір чисел в одне передавання.
        publishing?.cancel()
        publishing = Task {
            try? await Task.sleep(for:.milliseconds(250))
            guard !Task.isCancelled else { return }
            guard bridge.available else { sync = bridge.reason; return }
            if let data = try? Snapshot(db).packed() { sync = bridge.publish(data) }
        }
    }
    func accept(_ data: Data) {
        guard let e = try? JSONDecoder().decode(Event.self,from:data) else { return }
        do {
            var j = db; let old = j.history.count
            try j.receive(e); remote = true; db = j; remote = false
            if db.history.count > old, let s = db.history.first { show = false; complete(s) }
            publish()
        } catch { errorText = error.localizedDescription }
    }
    func effects() {
        #if DEBUG
        if disk is Fixture { scheduled = db.active?.deadline; return }
        #endif
        let a = db.active
        let date = a?.pause == nil ? a?.deadline : nil
        let center = UNUserNotificationCenter.current()
        let notice = db.alerts ? date.map { String($0.timeIntervalSince1970)+"-"+String(db.signal) } : nil
        let changed = notice != lastNotice || scheduled == nil
        if changed { center.removePendingNotificationRequests(withIdentifiers:["rest"]) }
        scheduled = date; lastNotice = notice
        if changed, db.alerts, let date, date.timeIntervalSinceNow > 0 {
            let c = UNMutableNotificationContent(); c.title = "Відпочинок завершено"; c.body = a?.current?.ex.name ?? ""
            // Беззвучний файл дає системну вібрацію без звуку.
            if db.signal == 1 { c.sound = .default }
            if db.signal == 0 { c.sound = UNNotificationSound(named:UNNotificationSoundName("silence.wav")) }
            c.interruptionLevel = .timeSensitive
            center.add(UNNotificationRequest(identifier:"rest",content:c,trigger:UNTimeIntervalNotificationTrigger(timeInterval:max(1,date.timeIntervalSinceNow),repeats:false)),withCompletionHandler:nil)
        }
        let prior = liveJob
        liveJob = Task {
            await prior?.value
            let all = Activity<TaktLive>.activities
            guard let a, ActivityAuthorizationInfo().areActivitiesEnabled else {
                for item in all { await item.end(nil,dismissalPolicy:.immediate) }
                return
            }
            let state = TaktLive.ContentState(name:a.current?.ex.name ?? "Такт",detail:nextLabel(a),until:date,paused:a.pause == nil ? nil : a.left(.now))
            let content = ActivityContent(state:state,staleDate:date)
            if let item = all.first { await item.update(content) }
            else { _ = try? Activity.request(attributes:TaktLive(),content:content,pushType:nil) }
        }
    }
    func tick() {
        guard let d = scheduled, d <= Date() else { return }
        scheduled = nil
        if d.timeIntervalSinceNow > -2 {
            if db.signal == 0 { UINotificationFeedbackGenerator().notificationOccurred(.success) }
            if db.signal == 1 {
                try? AVAudioSession.sharedInstance().setCategory(.ambient,options:[.mixWithOthers])
                AudioServicesPlaySystemSound(1104)
            }
        }
        // Завершення паузи не є правкою, тому версія сеансу для годинника лишається тією самою.
        guard var a = db.active else { return }
        a.deadline = nil; a.advance()
        remote = true; db.active = a; remote = false
    }
    func enableHealth() async {
        guard HKHealthStore.isHealthDataAvailable() else { errorText = "Здоров’я недоступне"; return }
        do {
            let t = HKObjectType.workoutType()
            try await health.requestAuthorization(toShare:[t],read:[HKQuantityType(.heartRate),HKQuantityType(.activeEnergyBurned)])
            db.health = health.authorizationStatus(for:t) == .sharingAuthorized
            if !db.health { errorText = "Дозвіл на запис відсутній" }
        } catch { errorText = error.localizedDescription }
    }
    func record(_ s: Session) async {
        guard let end = s.end else { return }
        do {
            let config = HKWorkoutConfiguration()
            config.activityType = .traditionalStrengthTraining; config.locationType = .indoor
            let builder = HKWorkoutBuilder(healthStore:health,configuration:config,device:.local())
            try await builder.beginCollection(at:s.start)
            try await builder.addMetadata([HKMetadataKeySyncIdentifier:s.id.uuidString,HKMetadataKeySyncVersion:1])
            try await builder.endCollection(at:end)
            _ = try await builder.finishWorkout()
            var found = [String]()
            for id in [HKQuantityTypeIdentifier.heartRate,.activeEnergyBurned] {
                let t = HKQuantityType(id)
                let predicate = HKQuery.predicateForSamples(withStart:s.start,end:end,options:.strictStartDate)
                let heart = id == .heartRate
                let query = HKStatisticsQueryDescriptor(predicate:.quantitySample(type:t,predicate:predicate),options:heart ? .discreteAverage:.cumulativeSum)
                if let stat = try await query.result(for:health), let q = heart ? stat.averageQuantity() : stat.sumQuantity() {
                    found.append(heart ? "\(Int(q.doubleValue(for:HKUnit.count().unitDivided(by:.minute())))) уд/хв" : "\(Int(q.doubleValue(for:.kilocalorie()))) ккал")
                }
            }
            metrics = found.joined(separator:" · ")
        } catch { errorText = "Здоров’я · " + error.localizedDescription }
    }
}
func nextLabel(_ s: Session) -> String {
    guard let b = s.current, let j = s.next else { return "Усі підходи закрито" }
    let row = b.rows[j]
    let set = row.kind == "W" ? "Розминка":"Підхід \(b.rows.prefix(j+1).filter{$0.kind != "W"}.count)"
    return set + " · " + row.result(b.ex.mode)
}

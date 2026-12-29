import SwiftUI
import WatchKit
import TaktCore
import UserNotifications

struct Local: Codable {
    var state = Snapshot(Journal()), queue = [Event]()
}
final class Relay: ObservableObject {
    @Published var local = (try? JSONDecoder().decode(Local.self,from:UserDefaults.standard.data(forKey:"log") ?? Data())) ?? Local()
    @Published var status = "Очікування iPhone"
    @Published var error = ""
    let bridge = Bridge(), mirror = Mirror()
    @Published var mirroring = UserDefaults.standard.bool(forKey:"mirroring") {
        didSet { UserDefaults.standard.set(mirroring,forKey:"mirroring"); follow() }
    }
    func follow() {
        mirror.follow(active:mirroring && local.state.active != nil,paused:local.state.active?.pause != nil)
    }
    var signalled: Date?
    init() {
        bridge.ready = { [weak self] in self?.flush() }
        bridge.onData = { [weak self] d in
            guard let self,let packet = try? Snapshot.unpack(d) else { return }
            guard packet.ack.isSuperset(of:self.local.state.ack) || self.local.queue.isEmpty else { return }
            self.local.queue.removeAll{packet.ack.contains($0.id)}
            if self.local.queue.isEmpty { self.local.state = packet; self.status = "Синхронізовано" }
            self.save()
        }
        mirror.failure = { [weak self] text in self?.error = text }
        bridge.start()
        follow()
    }
    func save() {
        follow()
        if let d = try? JSONEncoder().encode(local) { UserDefaults.standard.set(d,forKey:"log") }
        flush()
    }
    func flush() {
        for event in local.queue.prefix(1) {
            if let data = try? JSONEncoder().encode(event) { status = bridge.publish(data)+" · \(local.queue.count)" }
        }
    }
    func post(_ input: Session, finish: Bool = false) {
        var a = input
        a.revision = UUID()
        let event = Event(a,base:local.state.active?.revision,finish:finish)
        local.queue.append(event)
        if local.queue.count == 1,let data = try? JSONEncoder().encode(event) { mirror.send(data) }
        local.state.active = finish ? nil:a
        save()
    }
}
@main struct TaktWatch: App {
    @StateObject var relay = Relay()
    var body: some Scene { WindowGroup { WatchHome(r:relay) } }
}
struct WatchHome: View {
    @ObservedObject var r: Relay
    var body: some View {
        NavigationStack {
            if let a = r.local.state.active { WatchWorkout(r: r, a: a) } else { start }
        }
    }
    var start: some View {
        List {
            if r.local.state.plans.isEmpty { Text("Відкрийте Такт на iPhone й додайте шаблони.") }
            ForEach(r.local.state.plans) { p in
                Button { r.post(Session(p)) } label: {
                    VStack(alignment: .leading) { Text(p.title).font(.headline); Text("Вправ: \(p.blocks.count)").font(.footnote).foregroundStyle(.secondary) }
                }
            }
            Toggle("Пульс і фонова робота", isOn: $r.mirroring).font(.footnote)
            Text(r.status).font(.footnote).foregroundStyle(.secondary)
        }.navigationTitle("Такт")
    }
}
struct WatchWorkout: View {
    @ObservedObject var r: Relay
    let a: Session
    @State private var lastTap = Date.distantPast
    @State private var crown = 0.0
    @State private var field = 0
    @State private var draft: Row?
    @State private var confirm = false
    @State private var sending: Task<Void, Never>?
    @FocusState private var focus: Bool
    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if let date = a.deadline, a.pause == nil { rest(date) }
                if a.pause != nil {
                    Text("Пауза").font(.headline)
                    Button("Продовжити") { var x = a; x.toggle(.now); r.post(x) }.tint(Color.brand)
                } else if let b = a.current, let j = a.next { set(b, j) }
                else { Text("Усі підходи закрито") }
                if !r.error.isEmpty { Text(r.error).font(.footnote).foregroundStyle(.orange) }
                if a.pause == nil { Button("Пауза") { commit(); var x = r.local.state.active ?? a; x.toggle(.now); r.post(x) } }
                Button("Завершити") { confirm = true }
                    .confirmationDialog("Зберегти лише виконані підходи?", isPresented: $confirm) {
                        Button("Зберегти") { do { r.post(try a.finished(.now), finish: true) } catch { r.error = error.localizedDescription } }
                    }
                Text(r.status).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("\(min(a.index + 1, a.plan.blocks.count)) із \(a.plan.blocks.count)")
    }
    func rest(_ date: Date) -> some View {
        VStack(spacing: 2) {
            TimelineView(.periodic(from: .now, by: 1)) { t in
                Text(clock(a.left(t.date))).font(.system(size: 40, weight: .heavy).width(.expanded).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Color.brand)
                    .onChange(of: a.left(t.date), initial: true) { _, v in
                        if v == 0 && r.signalled != date { r.signalled = date; WKInterfaceDevice.current().play(.notification) }
                    }
            }
            HStack {
                Button("+30 с") { var x = a; x.adjust(30, now: .now); r.post(x) }
                Button("Далі") { var x = a; x.deadline = nil; r.post(x) }
            }.font(.footnote)
        }
    }
    func fields(_ m: Mode) -> [(Int, String)] {
        switch m {
        case .sides: return [(0, "Ліва, кг"), (1, "Ліва, повт."), (2, "Права, кг"), (3, "Права, повт.")]
        case .body: return [(1, "Повторення")]
        case .time, .cardio: return [(1, "Секунди")]
        default: return [(0, "Вага, кг"), (1, "Повторення")]
        }
    }
    func set(_ b: Block, _ j: Int) -> some View {
        let row = draft?.id == b.rows[j].id ? draft ?? b.rows[j] : b.rows[j]
        let list = fields(b.ex.mode), now = list[min(field, list.count - 1)]
        return VStack(spacing: 4) {
            Text(b.ex.name).font(.headline).multilineTextAlignment(.center)
            HStack(spacing: 3) {
                ForEach(b.rows) { x in Capsule().fill(x.done ? Color.brand : (x.id == b.rows[j].id ? Color.white : Color.gray.opacity(0.4))).frame(height: 4) }
            }.accessibilityElement(children: .ignore).accessibilityLabel("Виконано \(b.rows.filter(\.done).count) із \(b.rows.count)")
            Text("Минуле " + (b.previous(j, in: r.local.state.previous[b.ex.key])?.result(b.ex.mode) ?? "—")).font(.footnote).foregroundStyle(.secondary)
            Button { field = (field + 1) % list.count; focus = true } label: {
                VStack(spacing: 0) { Text(row.result(b.ex.mode)).font(.system(size: 26, weight: .heavy).width(.expanded).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.5); Text(now.1).font(.footnote).foregroundStyle(Color.brand) }
            }
            .focusable().focused($focus)
            .digitalCrownRotation($crown, from: -100000, through: 100000, by: 1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
            .onChange(of: crown) { old, new in turn(row, now.0, new - old, r.local.state.steps[b.ex.gear] ?? 2.5) }
            Button { check(j) } label: { Image(systemName: "checkmark").font(.title2.bold()).frame(maxWidth: .infinity, minHeight: 44) }
                .buttonStyle(.borderedProminent).tint(Color.brand).foregroundStyle(.black).accessibilityLabel("Виконати підхід")
        }
        .onAppear { focus = true }
        .onChange(of: b.rows[j].id) { _, _ in draft = nil; field = 0 }
    }
    func turn(_ row: Row, _ key: Int, _ d: Double, _ step: Double) {
        guard d != 0 else { return }
        var v = row
        func change(_ t: String, _ unit: Double) -> String { fmt(max(0, (number(t) ?? 0) + d.rounded() * unit)) }
        switch key {
        case 0: v.kg = change(v.kg, step)
        case 1: v.reps = change(v.reps, 1)
        case 2: v.rightKG = change(v.rightKG, step)
        default: v.right = change(v.right, 1)
        }
        draft = v
        // Поворот коронки передається один раз після зупинки, а не на кожному кроці.
        sending?.cancel()
        sending = Task { try? await Task.sleep(for: .seconds(1)); if !Task.isCancelled { commit() } }
    }
    func merged() -> Session {
        var x = r.local.state.active ?? a
        guard let draft else { return x }
        for i in x.plan.blocks.indices { if let k = x.plan.blocks[i].rows.firstIndex(where: { $0.id == draft.id && $0.open }) { x.plan.blocks[i].rows[k] = draft } }
        return x
    }
    func commit() {
        sending?.cancel()
        guard draft != nil else { return }
        let x = merged()
        draft = nil
        if x != r.local.state.active { r.post(x) }
    }
    func check(_ j: Int) {
        guard Date().timeIntervalSince(lastTap) > 0.5 else { return }
        lastTap = .now; sending?.cancel()
        var x = merged()
        do { try x.check(a.index, j, now: .now); draft = nil; field = 0; r.error = ""; r.post(x); WKInterfaceDevice.current().play(.success) }
        catch { r.error = error.localizedDescription }
    }
}
private extension Color { static let brand = Color(red: 1, green: 127 / 255, blue: 77 / 255) }

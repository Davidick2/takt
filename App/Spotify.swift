import SwiftUI
import AuthenticationServices
import CryptoKit
import Security
import TaktCore

typealias JSON = [String:Any]
struct Token: Codable {
    var access_token: String
    var refresh_token: String?
    var expires_in: Int
}
protocol Vault {
    func read() -> Token?
    func save(_ token: Token?) throws
}
struct Keys: Vault {
    let q: JSON = [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"ua.takt.connect",kSecAttrAccount as String:"spotify"]
    func read() -> Token? {
        var query = q, item: CFTypeRef?
        query[kSecReturnData as String] = true
        guard SecItemCopyMatching(query as CFDictionary,&item) == errSecSuccess, let d = item as? Data else { return nil }
        return try? JSONDecoder().decode(Token.self,from:d)
    }
    func save(_ token: Token?) throws {
        guard let token else {
            let code = SecItemDelete(q as CFDictionary)
            guard code == errSecSuccess || code == errSecItemNotFound else { throw Failure.format }
            return
        }
        let attrs: JSON = [kSecValueData as String:try JSONEncoder().encode(token),kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let code = SecItemUpdate(q as CFDictionary,attrs as CFDictionary)
        if code == errSecItemNotFound {
            guard SecItemAdd(q.merging(attrs){$1} as CFDictionary,nil) == errSecSuccess else { throw Failure.format }
        } else if code != errSecSuccess { throw Failure.format }
    }
}
enum RemoteError: String, LocalizedError {
    case denied = "Перевірте Premium, дозволений акаунт і доступ до керування."
    case login = "Увійдіть у Spotify знову."
    case cancel = "Вхід скасовано. Можна повторити."
    case missing = "Виберіть доступний пристрій Spotify."
    case limit = "Ліміт запитів. Спробуйте пізніше."
    case blocked = "Недоступно для цього пристрою або треку."
    case failed = "Не вдалося отримати відповідь Spotify."
    var errorDescription: String? { rawValue }
}
extension Data {
    var url64: String { base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"") }
}
struct Device: Identifiable { let id, name: String; let restricted: Bool }
struct Playlist: Identifiable { let id,name,uri: String; var image: URL? = nil }
@MainActor final class Spotify: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    typealias Transport = (URLRequest) async throws -> (Data,HTTPURLResponse)
    let transport: Transport, vault: Vault
    static let uri = "ua.takt.journal.connect://oauth/spotify"
    /// Client ID із Local.xcconfig. Якщо його немає, береться введений у вкладці «Музика».
    static let built = Bundle.main.object(forInfoDictionaryKey:"SPOTIFY_CLIENT_ID") as? String ?? ""
    @Published var client = Spotify.built.isEmpty ? UserDefaults.standard.string(forKey:"client") ?? "" : Spotify.built
    static func valid(_ id: String) -> Bool { id.range(of:"^[0-9a-f]{32}$",options:.regularExpression) != nil }
    func configure(_ id: String) {
        client = id.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
        UserDefaults.standard.set(client,forKey:"client"); message = ""
    }
    static func launch() -> Spotify {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-TaktMusic") { return demo() }
        #endif
        return Spotify()
    }
    /// Читає стан лише після очікуваного кінця треку або раз на 30 секунд у відкритому застосунку.
    func poll() {
        guard connected, !quota, (retry ?? .distantPast) <= .now else { return }
        let gone = Date().timeIntervalSince(max(polled,sampled)), left = (duration-position)/1000+1
        guard gone > (playing ? min(30,max(3,left)) : 60) else { return }
        polled = .now
        enqueue(quietly:true) { try await self.read() }
    }
    @Published var connected = false
    @Published var message = ""
    @Published var playing = false
    @Published var title = ""
    @Published var artist = ""
    @Published var selected = ""
    @Published var device = ""
    @Published var artwork: URL?
    @Published var link: URL?
    @Published var devices = [Device]()
    @Published var lists = [Playlist]()
    @Published var more = true
    @Published var position = 0.0
    @Published var duration = 1.0
    @Published var sampled = Date()
    @Published var blocked = Set<String>()
    @Published var retry: Date?
    @Published var pin = UserDefaults.standard.string(forKey:"pin") ?? "" { didSet { UserDefaults.standard.set(pin,forKey:"pin") } }
    var polled = Date.distantPast
    var quota = false, offset = 0, generation = UUID()
    private var auth: ASWebAuthenticationSession?, tail: Task<Void,Never>?, refresh: Task<Void,Error>?
    private let network: URLSession
    init(vault: Vault = Keys(), transport: Transport? = nil) {
        self.vault = vault
        let net = URLSession(configuration:.ephemeral)
        self.network = net
        self.transport = transport ?? { req in
            let (d,r) = try await net.data(for:req)
            guard let http = r as? HTTPURLResponse else { throw RemoteError.failed }
            return (d,http)
        }
        super.init()
        connected = vault.read() != nil
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-TaktUITest") && !ProcessInfo.processInfo.arguments.contains("-TaktMusic") { connected = false }
        #endif
    }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? UIWindow()
    }
    static func code(_ url: URL?, state: String) throws -> String {
        guard let url else { throw RemoteError.cancel }
        guard let c = URLComponents(url:url,resolvingAgainstBaseURL:false), url.absoluteString.components(separatedBy:"?").first == uri, c.fragment == nil,
              let q = c.queryItems, q.filter({$0.name == "state"}).count == 1, q.first(where:{$0.name == "state"})?.value == state,
              q.filter({$0.name == "code"}).count == 1, let v = q.first(where:{$0.name == "code"})?.value, !v.isEmpty else { throw RemoteError.login }
        return v
    }
    func login() {
        guard Bundle.main.object(forInfoDictionaryKey:"SPOTIFY_REDIRECT_URI") as? String == Self.uri else {
            message = "Перевірте адресу повернення в налаштуваннях збірки."
            return
        }
        func random() -> String { Data((0..<48).map { _ in UInt8.random(in:0...255) }).url64 }
        let verifier = random(), state = random(), gen = generation
        var c = URLComponents(string:"https://accounts.spotify.com/authorize")!
        let params = ["client_id":client,"response_type":"code","redirect_uri":Self.uri,"scope":"user-read-playback-state user-modify-playback-state playlist-read-private","state":state,"code_challenge_method":"S256","code_challenge":Data(SHA256.hash(data:Data(verifier.utf8))).url64]
        c.queryItems = params.map { URLQueryItem(name:$0.key,value:$0.value) }
        auth = ASWebAuthenticationSession(url:c.url!,callbackURLScheme:URL(string:Self.uri)?.scheme) { [weak self] url,_ in
            Task { @MainActor in
                guard let self, self.generation == gen else { return }
                do {
                    let v = try Self.code(url,state:state)
                    try await self.token(["grant_type":"authorization_code","code":v,"redirect_uri":Self.uri,"code_verifier":verifier])
                    self.update(manual:true)
                } catch { self.message = error.localizedDescription }
            }
        }
        auth?.presentationContextProvider = self
        if auth?.start() != true { message = RemoteError.cancel.rawValue }
    }
    func disconnect() {
        generation = UUID(); auth?.cancel(); tail?.cancel(); refresh?.cancel(); refresh = nil
        network.getAllTasks { tasks in tasks.forEach { $0.cancel() } }
        connected = false; lists = []; devices = []; pin = ""; selected = ""; offset = 0; more = true
        clear(); message = "Щоб відкликати доступ, відкрийте застосунки акаунта Spotify."
        do { try vault.save(nil) } catch { message = "Не вдалося видалити ключ. Повторіть після розблокування." }
    }
    func token(_ fields: [String:String]) async throws {
        let gen = generation
        var r = URLRequest(url:URL(string:"https://accounts.spotify.com/api/token")!)
        r.httpMethod = "POST"; r.setValue("application/x-www-form-urlencoded",forHTTPHeaderField:"Content-Type")
        r.httpBody = Data((fields.merging(["client_id":client]){$1}).map { key,value in
            key + "=" + (value.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? "")
        }.joined(separator:"&").utf8)
        let (d,h) = try await transport(r)
        guard generation == gen else { throw CancellationError() }
        if h.statusCode == 429 { try limit(h,d) }
        if (try? JSONSerialization.jsonObject(with:d) as? JSON)?["error"] as? String == "invalid_grant" { disconnect(); throw RemoteError.login }
        guard h.statusCode == 200 else { throw RemoteError.login }
        var t = try JSONDecoder().decode(Token.self,from:d)
        t.refresh_token = t.refresh_token ?? fields["refresh_token"]
        try vault.save(t); connected = true
    }
    func renew() async throws {
        if let refresh { return try await refresh.value }
        guard let key = vault.read()?.refresh_token else { disconnect(); throw RemoteError.login }
        let job = Task { try await self.token(["grant_type":"refresh_token","refresh_token":key]) }
        refresh = job; defer { refresh = nil }
        try await job.value
    }
    func limit(_ h: HTTPURLResponse,_ d: Data) throws -> Never {
        retry = Date().addingTimeInterval(Double(h.value(forHTTPHeaderField:"Retry-After") ?? "") ?? 60)
        quota = String(decoding:d,as:UTF8.self).contains("QUOTA_EXCEEDED")
        throw RemoteError.limit
    }
    @discardableResult func request(_ path: String,_ method: String = "GET",body: JSON? = nil,again: Bool = true) async throws -> JSON {
        if quota || (retry ?? .distantPast) > Date() { throw RemoteError.limit }
        if retry != nil { retry = nil }
        guard let t = vault.read(), connected else { throw RemoteError.login }
        let gen = generation
        var r = URLRequest(url:URL(string:"https://api.spotify.com/v1/me/"+path)!,timeoutInterval:15)
        r.httpMethod = method; r.setValue("Bearer "+t.access_token,forHTTPHeaderField:"Authorization")
        if let body { r.httpBody = try JSONSerialization.data(withJSONObject:body); r.setValue("application/json",forHTTPHeaderField:"Content-Type") }
        let (d,h) = try await transport(r)
        guard gen == generation else { throw CancellationError() }
        switch h.statusCode {
        case 204: return [:]
        case 200...203,205...299: return (try? JSONSerialization.jsonObject(with:d) as? JSON) ?? [:]
        case 401 where again:
            if vault.read()?.access_token == t.access_token { try await renew() }
            return try await request(path,method,body:body,again:false)
        case 401: disconnect(); throw RemoteError.login
        case 403: throw RemoteError.denied
        case 404:
            if path != "player/devices" { try? await discover() }
            throw RemoteError.missing
        case 429: try limit(h,d)
        default: throw RemoteError.failed
        }
    }
    func clear() {
        title = ""; artist = ""; artwork = nil; link = nil; playing = false; device = ""; duration = 1; position = 0; blocked = []
    }
    func discover() async throws {
        let data = try await request("player/devices")
        devices = (data["devices"] as? [JSON] ?? []).compactMap { a in
            guard let id = a["id"] as? String else { return nil }
            return Device(id:id,name:a["name"] as? String ?? id,restricted:a["is_restricted"] as? Bool ?? true)
        }
        if !devices.contains(where:{$0.id == selected && !$0.restricted}) { selected = "" }
    }
    func read() async throws {
        let a = try await request("player")
        clear(); sampled = Date()
        guard let dev = a["device"] as? JSON else { return }
        device = dev["id"] as? String ?? ""
        if dev["is_restricted"] as? Bool == true { blocked.insert("*") }
        let actions = a["actions"] as? JSON ?? [:]
        for (k,v) in actions["disallows"] as? [String:Bool] ?? [:] where v { blocked.insert(k) }
        playing = a["is_playing"] as? Bool ?? false
        position = a["progress_ms"] as? Double ?? 0
        guard let song = a["item"] as? JSON else { return }
        title = song["name"] as? String ?? ""
        artist = (song["artists"] as? [JSON] ?? []).compactMap { $0["name"] as? String }.joined(separator:", ")
        let album = song["album"] as? JSON
        artwork = URL(string:(album?["images"] as? [JSON])?.first?["url"] as? String ?? "")
        link = URL(string:(song["external_urls"] as? JSON)?["spotify"] as? String ?? "")
        duration = max(1,song["duration_ms"] as? Double ?? 1)
    }
    func page() async throws {
        let data = try await request("playlists?limit=20&offset=\(offset)")
        let items = data["items"] as? [Any] ?? []
        for case let a as JSON in items {
            if let id = a["id"] as? String, let uri = a["uri"] as? String, !lists.contains(where:{$0.id == id}) {
                let cover = (a["images"] as? [JSON])?.last?["url"] as? String
                lists.append(Playlist(id:id,name:a["name"] as? String ?? id,uri:uri,image:cover.flatMap(URL.init(string:))))
            }
        }
        offset += items.count; more = data["next"] is String && !items.isEmpty
    }
    func enqueue(quietly: Bool = false,_ action: @escaping @MainActor () async throws -> Void) {
        let prev = tail, gen = generation
        tail = Task {
            await prev?.value
            guard gen == generation, connected else { return }
            if !quietly { message = "" }
            do { try await action() }
            catch is CancellationError {}
            catch let e as URLError where e.code == .notConnectedToInternet || e.code == .networkConnectionLost { if gen == generation { message = "Немає інтернету. Тренування працює без нього." } }
            catch { if gen == generation || !connected { message = error.localizedDescription } }
        }
    }
    func update(manual: Bool = false) {
        guard connected else { return }
        if manual && (retry ?? .distantPast) <= Date() { quota = false; retry = nil }
        guard !quota else { return }
        enqueue { try await self.read(); try await self.discover(); if self.offset == 0 { try await self.page() } }
    }
    func command(_ cmd: String,_ uri: String? = nil) async throws {
        let target = selected.isEmpty ? device : selected
        guard !target.isEmpty,let dev = devices.first(where:{$0.id == target}) else { throw RemoteError.missing }
        let key = ["play":"resuming","pause":"pausing","next":"skipping_next","previous":"skipping_prev"][cmd] ?? ""
        guard !dev.restricted, target != device || (!blocked.contains("*") && !blocked.contains(key)) else { throw RemoteError.blocked }
        let id = target.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? ""
        try await request("player/\(cmd)?device_id=\(id)",["play","pause"].contains(cmd) ? "PUT" : "POST",body:uri.map { ["context_uri":$0] })
        try await Task.sleep(for:.milliseconds(500)); try await read()
    }
    func send(_ cmd: String,_ uri: String? = nil) {
        enqueue {
            do { try await self.command(cmd,uri) }
            catch let e as URLError where e.code == .timedOut {
                try? await self.read()
                throw e
            }
        }
    }
}

struct Controls: View {
    @EnvironmentObject var music: Spotify
    var compact = false
    var body: some View {
        HStack(spacing: compact ? 0 : 28) {
            if !compact { button("Попередній трек", "backward.fill", "skipping_prev") { music.send("previous") } }
            button(music.playing ? "Поставити музику на паузу" : "Відтворити музику", music.playing ? "pause.fill" : "play.fill", music.playing ? "pausing" : "resuming", main: !compact) { music.send(music.playing ? "pause" : "play") }
            button("Наступний трек", "forward.fill", "skipping_next") { music.send("next") }
        }.frame(maxWidth: compact ? nil : .infinity)
    }
    func button(_ title: String, _ icon: String, _ rule: String, main: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(main ? .title : .title3)
                .frame(width: main ? 64 : 44, height: main ? 64 : 44)
                .background(main ? Color.mintInk : .clear, in: Circle())
                .foregroundStyle(main ? Color.ink : Color.words).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(music.blocked.contains("*") || music.blocked.contains(rule)).accessibilityLabel(title)
    }
}
struct Music: View {
    @EnvironmentObject var m: Spotify
    @Environment(\.openURL) private var open
    @State private var search = ""
    @State private var client = ""
    @State private var leave = false
    var body: some View {
        List {
            if !m.message.isEmpty || m.retry != nil {
                Section {
                    if !m.message.isEmpty { Label(m.message, systemImage: "info.circle") }
                    if let date = m.retry { Text("Запити стануть доступні " + label(date, "d MMMM о HH:mm:ss")).foregroundStyle(Color.quiet).monospacedDigit() }
                }.card()
            }
            if m.connected { player; playlists; account } else if m.client.isEmpty { setup } else { login }
        }
        .journal()
        .navigationTitle("Музика")
        .onAppear { m.update() }
        .refreshable { m.update(manual: true) }
        .confirmationDialog("Від’єднати Spotify?", isPresented: $leave, titleVisibility: .visible) {
            Button("Від’єднати", role: .destructive) { m.disconnect() }
        } message: { Text("Ключі й список плейлистів буде видалено з iPhone.") }
    }
    @ViewBuilder var setup: some View {
        Section {
            Text("Такт керує вашим Spotify на вибраному пристрої. Потрібні Premium і безкоштовний Client ID.")
            step(1, "Відкрийте Spotify Dashboard і створіть застосунок із доступом Web API.")
            Button("Відкрити Dashboard", systemImage: "safari") { open(URL(string: "https://developer.spotify.com/dashboard")!) }.buttonStyle(QuietButton())
            step(2, "Додайте в Redirect URIs цю адресу без змін.")
            Text(Spotify.uri).font(.callout.monospaced()).textSelection(.enabled)
            Button("Копіювати адресу", systemImage: "doc.on.doc") { UIPasteboard.general.string = Spotify.uri }.buttonStyle(QuietButton())
            step(3, "Скопіюйте Client ID сюди. Client Secret не потрібен.")
            TextField("Client ID, 32 символи", text: $client).font(.callout.monospaced()).textInputAutocapitalization(.never).autocorrectionDisabled().frame(minHeight: 44)
            Button("Зберегти Client ID") { m.configure(client) }.buttonStyle(MainButton())
                .disabled(!Spotify.valid(client.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()))
        } header: { Text("Налаштування Spotify") } footer: { Text("Тренування працює і без музики.") }.card().listRowSeparator(.hidden)
    }
    func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) { Text("\(n)").font(.headline).foregroundStyle(Color.accentInk); Text(text) }
    }
    var login: some View {
        Section {
            Text("Увійдіть під акаунтом Premium, якому дозволено доступ у вашому застосунку Spotify.")
            Button("Увійти в Spotify") { m.login() }.buttonStyle(MainButton())
            if Spotify.built.isEmpty { Button("Змінити Client ID") { client = m.client; m.configure("") }.buttonStyle(QuietButton()) }
        }.card().listRowSeparator(.hidden)
    }
    var player: some View {
        Section {
            if m.title.isEmpty {
                Text("Зараз нічого не грає").font(.title3.bold())
                Text(m.devices.contains { !$0.restricted } ? "Виберіть пристрій і запустіть плейлист." : "Активного пристрою немає. Відкрийте Spotify, увімкніть будь-який трек і поверніться сюди.").foregroundStyle(Color.quiet)
            } else {
                AsyncImage(url: m.artwork) { $0.resizable().scaledToFit() } placeholder: { Image(systemName: "music.note").font(.largeTitle).foregroundStyle(Color.quiet).frame(maxWidth: .infinity, minHeight: 200).background(Color.raised) }
                    .frame(maxWidth: .infinity, maxHeight: 260).clipShape(RoundedRectangle(cornerRadius: 4)).accessibilityLabel("Обкладинка альбому")
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.title).font(.title2.bold())
                    Text(m.artist).foregroundStyle(Color.quiet)
                }
                TimelineView(.periodic(from: .now, by: 1)) { t in
                    let now = min(m.duration, m.position + (m.playing ? t.date.timeIntervalSince(m.sampled) * 1000 : 0))
                    VStack(spacing: 4) {
                        ProgressView(value: max(0, now), total: m.duration)
                        HStack { Text(clock(Int(now / 1000))); Spacer(); Text(clock(Int(m.duration / 1000))) }.font(.subheadline).foregroundStyle(Color.quiet).monospacedDigit()
                    }
                }
            }
            Controls()
            Picker("Пристрій", selection: $m.selected) {
                Text(m.devices.first { $0.id == m.device }?.name ?? "Активний").tag("")
                ForEach(m.devices.filter { !$0.restricted && $0.id != m.device }) { Text($0.name).tag($0.id) }
            }
            Flow {
                Button("Оновити", systemImage: "arrow.clockwise") { m.update(manual: true) }
                Button("Відкрити Spotify", systemImage: "arrow.up.right") { spotify() }
            }.buttonStyle(QuietButton())
        } footer: { if !m.title.isEmpty { Text("Музику, назви й обкладинки надає Spotify.") } }.card().listRowSeparator(.hidden)
    }
    func spotify() {
        let web = m.link ?? URL(string: "https://open.spotify.com/")!
        open(URL(string: "spotify:")!) { ok in if !ok { open(web) } }
    }
    var playlists: some View {
        Section("Мої плейлисти") {
            if m.lists.count > 8 || !search.isEmpty { TextField("Знайти плейлист", text: $search).frame(minHeight: 44) }
            let list = m.lists.filter { search.isEmpty || $0.name.localizedStandardContains(search) }
            ForEach(list.filter { $0.id == m.pin } + list.filter { $0.id != m.pin }) { p in
                HStack(spacing: 12) {
                    Button { m.send("play", p.uri) } label: {
                        HStack(spacing: 12) {
                            AsyncImage(url: p.image) { $0.resizable().scaledToFill() } placeholder: { Image(systemName: "music.note.list").frame(width: 48, height: 48).background(Color.raised) }
                                .frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 4))
                            Text(p.name).foregroundStyle(Color.words).multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }.contentShape(Rectangle())
                    }.accessibilityLabel("Запустити " + p.name)
                    Button { m.pin = p.id == m.pin ? "" : p.id } label: { Image(systemName: p.id == m.pin ? "pin.fill" : "pin").frame(width: 44, height: 44) }
                        .accessibilityLabel(p.id == m.pin ? "Відкріпити плейлист" : "Закріпити плейлист")
                }.buttonStyle(.borderless)
            }
            if m.lists.isEmpty && !m.more { Text("У вашому акаунті ще немає плейлистів.").foregroundStyle(Color.quiet) }
            if m.more { Button("Завантажити ще") { m.enqueue { try await m.page() } }.frame(minHeight: 44) }
        }.card()
    }
    var account: some View {
        Section {
            Button("Від’єднати Spotify", role: .destructive) { leave = true }.frame(minHeight: 44)
        } footer: { Text("Повністю відкликати дозвіл можна в налаштуваннях акаунта Spotify, розділ «Застосунки».") }.card()
    }
}
import SwiftUI
import TaktCore

@main struct TaktApp: App {
    @StateObject private var s = Store()
    @StateObject private var music = Spotify.launch()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Root().environmentObject(s).environmentObject(music)
                .environment(\.locale, Locale(identifier: "uk_UA"))
                .preferredColorScheme(s.db.theme == 1 ? .dark : (s.db.theme == 2 ? .light : nil))
                .tint(.accentInk)
                .onChange(of: phase) { _, p in if p == .active { s.tick(); music.update() } }
                .task(id: phase) {
                    while phase == .active && !Task.isCancelled {
                        s.tick()
                        music.poll()
                        try? await Task.sleep(for: .milliseconds(500))
                    }
                }
        }
    }
}
struct Root: View {
    @EnvironmentObject var s: Store
    var body: some View {
        TabView(selection: $s.tab) {
            page(Today()).tabItem { Label("Сьогодні", systemImage: "sun.max") }.tag(0)
            page(Library()).tabItem { Label("Вправи", systemImage: "dumbbell") }.tag(1)
            page(History()).tabItem { Label("Історія", systemImage: "calendar") }.tag(2)
            page(Music()).tabItem { Label("Музика", systemImage: "music.note") }.tag(3)
            page(Profile()).tabItem { Label("Профіль", systemImage: "person") }.tag(4)
        }
        .fullScreenCover(isPresented: $s.show) { Workout().errors(s) }
        .sheet(isPresented: $s.setup) { Setup() }
        .sheet(item: $s.summary) { a in NavigationStack { Detail(session: a, summary: true) } }
        .sheet(isPresented: $s.importFile) { Importer() }
        .errors(s)
    }
    /// Панель повернення до тренування лежить над вкладками, тому додається до кожної окремо.
    func page<V: View>(_ v: V) -> some View {
        NavigationStack { v }.safeAreaInset(edge: .bottom, spacing: 0) {
            if let a = s.db.active, !s.show { Resume(a: a) { s.show = true } }
        }
    }
}
struct Resume: View {
    let a: Session
    let open: () -> Void
    var body: some View {
        Button(action: open) {
            HStack(spacing: 10) {
                Mark(progress: progress)
                VStack(alignment: .leading, spacing: 1) {
                    Text(a.current?.ex.name ?? a.plan.title).font(.subheadline.bold()).lineLimit(1)
                    Text(nextLabel(a)).font(.subheadline).foregroundStyle(Color.quiet).lineLimit(1)
                }
                Spacer(minLength: 4)
                TimelineView(.periodic(from: .now, by: 1)) { t in
                    Text(clock(a.left(t.date) > 0 ? a.left(t.date) : a.elapsed(t.date))).font(.headline).monospacedDigit()
                        .foregroundStyle(a.left(t.date) > 0 ? Color.accentInk : Color.words)
                }
                Image(systemName: "chevron.up")
            }
            .foregroundStyle(Color.words)
            .padding(.horizontal, 16).frame(minHeight: 56)
            .background(Color.panel)
            .overlay(alignment: .top) { Rectangle().fill(Color.accentInk).frame(height: 1) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Повернутися до тренування. " + (a.current?.ex.name ?? ""))
        .accessibilityIdentifier("resume")
    }
    var progress: Double {
        let rows = a.plan.blocks.flatMap(\.rows)
        return rows.isEmpty ? 0 : Double(rows.filter { !$0.open }.count) / Double(rows.count)
    }
}

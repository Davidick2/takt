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
            HStack(spacing: 12) {
                if let e = a.current?.ex { Pose(e: e).frame(width: 50, height: 50).accessibilityHidden(true) } else { Mark(progress: progress, color: .white, track: .white.opacity(0.3)) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(a.current?.ex.name ?? a.plan.title).font(.subheadline.bold()).lineLimit(1)
                    Text(nextLabel(a)).font(.subheadline).lineLimit(1)
                }
                Spacer(minLength: 4)
                TimelineView(.periodic(from: .now, by: 1)) { t in
                    HStack(spacing: 6) {
                        if a.left(t.date) > 0 { Image(systemName: "timer").font(.subheadline.bold()).accessibilityHidden(true) }
                        Text(clock(a.left(t.date) > 0 ? a.left(t.date) : a.elapsed(t.date))).digits(20)
                    }
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14).frame(minHeight: 62)
            .background(Hue.of(a.original).paint, in: RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .bottomLeading) { Track(value: progress, style: Color.white, height: 4, back: .white.opacity(0.25)).padding(.horizontal, 20).padding(.bottom, 5) }
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.25), lineWidth: 1))
            .padding(.horizontal, 12).padding(.vertical, 6)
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

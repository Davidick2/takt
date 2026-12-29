import SwiftUI
import AVFoundation
import TaktCore

/// Готові 3D-кадри й відео вправ із теки Moves.
enum Moves {
    private static let cache = NSCache<NSString, UIImage>()
    static func image(_ e: Exercise) -> UIImage? {
        guard let id = e.clip else { return nil }
        if let ready = cache.object(forKey: id as NSString) { return ready }
        guard let url = file(id, "webp"), let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: id as NSString)
        return image
    }
    static func movie(_ e: Exercise) -> URL? { e.clip.flatMap { file($0, "mp4") } }
    static func file(_ id: String, _ type: String) -> URL? { Bundle.main.url(forResource: id, withExtension: type, subdirectory: "Moves") }
}

/// Людина у вправі на прозорому тлі.
struct Pose: View {
    let e: Exercise
    var body: some View {
        Group {
            if let image = Moves.image(e) { Image(uiImage: image).resizable().scaledToFit() }
            else { Image(systemName: "figure.strengthtraining.traditional").resizable().scaledToFit().padding(10).foregroundStyle(Color.quiet) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(e.name)
    }
}
/// Мала фігура вправи для списків, просто на тлі екрана.
struct Portrait: View {
    let e: Exercise
    var size: CGFloat = 46
    var body: some View {
        Pose(e: e).frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// Відео без звуку, яке повторюється без кінця й не зупиняє музику.
@MainActor final class Reel {
    let player = AVQueuePlayer()
    private let looper: AVPlayerLooper
    init(_ url: URL) {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        player.isMuted = true
        player.allowsExternalPlayback = false
        player.preventsDisplaySleepDuringVideoPlayback = false
    }
}
private struct Screen: UIViewRepresentable {
    final class Surface: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var film: AVPlayerLayer? { layer as? AVPlayerLayer }
    }
    let player: AVPlayer
    func makeUIView(context: Context) -> Surface {
        let v = Surface()
        v.backgroundColor = .white
        v.film?.videoGravity = .resizeAspect
        v.film?.player = player
        return v
    }
    func updateUIView(_ v: Surface, context: Context) { if v.film?.player !== player { v.film?.player = player } }
}
/// 3D-показ вправи на білому тлі. За зменшеного руху чекає на дотик.
struct Demo: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.scenePhase) private var phase
    let e: Exercise
    @State private var reel: Reel?
    @State private var playing = false
    var body: some View {
        VStack(spacing: 0) {
            Button { playing.toggle() } label: {
                ZStack {
                    Color.white
                    if let reel { Screen(player: reel.player) } else { Pose(e: e).padding(12) }
                }
                .aspectRatio(4 / 3, contentMode: .fit)
                .overlay(alignment: .bottomTrailing) {
                    if reel != nil {
                        Image(systemName: playing ? "pause.fill" : "play.fill").font(.caption).foregroundStyle(.white)
                            .frame(width: 24, height: 24).background(Color.brand, in: Circle()).padding(.horizontal, 10).padding(.vertical, 7)
                            .background(Color(red: 0.80, green: 0.91, blue: 1), in: RoundedRectangle(cornerRadius: 10)).padding(12)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).disabled(reel == nil)
            .accessibilityLabel((playing ? "Зупинити показ руху. " : "Показати рух. ") + e.name)
            if let id = e.clip, id != e.id, let near = Exercise.all.first(where: { $0.id == id }) {
                Text("Показано схожу вправу: " + near.name).font(.subheadline).foregroundStyle(Color.ink).padding(12)
            }
        }
        .background(.white).clipShape(RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.line, lineWidth: 1))
        .onAppear {
            if reel == nil, let url = Moves.movie(e) { reel = Reel(url) }
            playing = reel != nil && !still
            run()
        }
        .onDisappear { reel?.player.pause() }
        .onChange(of: playing) { _, _ in run() }
        .onChange(of: phase) { _, p in if p == .active { run() } }
    }
    private func run() { if playing { reel?.player.play() } else { reel?.player.pause() } }
}
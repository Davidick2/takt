import WidgetKit
import ActivityKit
import SwiftUI

private let mint = Color(red: 83 / 255, green: 225 / 255, blue: 193 / 255)
struct Remaining: View {
    let v: TaktLive.ContentState
    var body: some View {
        let now = Date()
        if let n = v.paused { Label(String(format: "%d:%02d", n / 60, n % 60), systemImage: "pause.fill").monospacedDigit() }
        else if let end = v.until, end > now { Text(timerInterval: now...end, countsDown: true).monospacedDigit().multilineTextAlignment(.trailing) }
        else { Image(systemName: "dumbbell.fill") }
    }
}
@main struct LiveWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TaktLive.self) { c in
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.state.until == nil || c.isStale ? "Зараз" : "Відпочинок, далі").font(.caption).foregroundStyle(.secondary)
                    Text(c.state.name).font(.headline).lineLimit(2)
                    Text(c.state.detail).font(.subheadline).monospacedDigit()
                }
                Spacer(minLength: 0)
                Remaining(v: c.state).font(.system(size: 34, weight: .bold)).foregroundStyle(mint).frame(maxWidth: 120, alignment: .trailing)
            }
            .padding()
            .activityBackgroundTint(Color(red: 12 / 255, green: 16 / 255, blue: 19 / 255)).foregroundStyle(.white)
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text(c.state.name).font(.headline).lineLimit(2) }
                DynamicIslandExpandedRegion(.trailing) { Remaining(v: c.state).font(.title.bold()).foregroundStyle(mint).frame(maxWidth: 100, alignment: .trailing) }
                DynamicIslandExpandedRegion(.bottom) { Text(c.state.detail).monospacedDigit().frame(maxWidth: .infinity, alignment: .leading) }
            } compactLeading: { Image(systemName: "dumbbell.fill").foregroundStyle(mint) }
              compactTrailing: { Remaining(v: c.state).foregroundStyle(mint).frame(maxWidth: 52) }
              minimal: { Remaining(v: c.state).foregroundStyle(mint).frame(maxWidth: 40).minimumScaleFactor(0.6) }
        }
    }
}
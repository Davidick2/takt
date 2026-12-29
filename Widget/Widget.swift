import WidgetKit
import ActivityKit
import SwiftUI

private let brand = Color(red: 1, green: 0.50, blue: 0.30)
struct Remaining: View {
    let v: TaktLive.ContentState
    var body: some View {
        let now = Date()
        if let n = v.paused { Label(String(format: "%d:%02d", n / 60, n % 60), systemImage: "pause.fill").monospacedDigit() }
        else if let end = v.until, end > now { Text(timerInterval: now...end, countsDown: true).monospacedDigit().multilineTextAlignment(.trailing) }
        else { Image(systemName: "dumbbell.fill") }
    }
}
/// Смуга відпочинку, яку система веде сама без оновлень із застосунку.
struct Line: View {
    let v: TaktLive.ContentState
    var body: some View {
        let now = Date()
        if v.paused == nil, let end = v.until, end > now {
            ProgressView(timerInterval: now...end, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }.tint(brand).accessibilityHidden(true)
        }
    }
}
@main struct LiveWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TaktLive.self) { c in
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.state.until == nil || c.isStale ? "Зараз" : "Відпочинок, далі").font(.caption).foregroundStyle(.secondary)
                        Text(c.state.name).font(.headline).lineLimit(2)
                        Text(c.state.detail).font(.subheadline.weight(.semibold)).monospacedDigit()
                    }
                    Spacer(minLength: 0)
                    Remaining(v: c.state).font(.system(size: 50, weight: .heavy).width(.compressed)).minimumScaleFactor(0.6).foregroundStyle(brand).frame(maxWidth: 150, alignment: .trailing)
                }
                Line(v: c.state)
            }
            .padding()
            .activityBackgroundTint(Color(red: 14 / 255, green: 16 / 255, blue: 21 / 255)).foregroundStyle(.white)
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text(c.state.name).font(.headline).lineLimit(2) }
                DynamicIslandExpandedRegion(.trailing) { Remaining(v: c.state).font(.system(size: 34, weight: .heavy).width(.compressed)).minimumScaleFactor(0.6).foregroundStyle(brand).frame(maxWidth: 110, alignment: .trailing) }
                DynamicIslandExpandedRegion(.bottom) { VStack(alignment: .leading, spacing: 8) { Text(c.state.detail).font(.subheadline.weight(.semibold)).monospacedDigit(); Line(v: c.state) }.frame(maxWidth: .infinity, alignment: .leading) }
            } compactLeading: { Image(systemName: "dumbbell.fill").foregroundStyle(brand) }
              compactTrailing: { Remaining(v: c.state).foregroundStyle(brand).frame(maxWidth: 52) }
              minimal: { Remaining(v: c.state).foregroundStyle(brand).frame(maxWidth: 40).minimumScaleFactor(0.6) }
        }
    }
}
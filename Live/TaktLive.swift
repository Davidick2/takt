import ActivityKit
import Foundation
struct TaktLive: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var name,detail: String
        var until: Date?
        var paused: Int?
    }
}

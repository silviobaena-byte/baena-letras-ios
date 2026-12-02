import ActivityKit

struct LyricsAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var current: String
        var next: String
        var status: String
    }
    var song: String
    var artist: String
}

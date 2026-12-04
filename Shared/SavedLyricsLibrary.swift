import Foundation

struct SavedLyric: Codable, Identifiable {
    var id: String // Key of the title/artist received from search or Shortcuts.
    var title: String
    var artist: String
    var album: String
    var duration: Double
    var lrc: String
    var compensation: Double
}

struct SavedLyricsLibrary: Codable {
    private(set) var entries: [SavedLyric] = []
    static let capacity = 20
    static func key(title: String, artist: String) -> String {
        let normalize: (String) -> String = {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
                .precomposedStringWithCanonicalMapping.lowercased(with: Locale(identifier: "en_US_POSIX"))
        }
        return (try? JSONEncoder().encode([normalize(title), normalize(artist)]).base64EncodedString()) ?? ""
    }
    func find(title: String, artist: String) -> SavedLyric? {
        entries.first { $0.id == Self.key(title: title, artist: artist) }
    }
    mutating func remember(_ item: SavedLyric) {
        guard !item.lrc.isEmpty else { return }
        entries.removeAll { $0.id == item.id }
        var safe = item
        safe.compensation = min(10, max(-10, item.compensation.isFinite ? item.compensation : 0))
        entries.insert(safe, at: 0)
        entries = Array(entries.prefix(Self.capacity))
    }
    mutating func remove(id: String) { entries.removeAll { $0.id == id } }
    mutating func setCompensation(id: String, value: Double) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].compensation = min(10, max(-10, value.isFinite ? value : 0))
    }
}

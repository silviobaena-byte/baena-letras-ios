import Foundation

struct LyricLine: Identifiable, Equatable {
    let id: Int
    let time: TimeInterval
    let text: String
}

enum LRC {
    static func parse(_ source: String) -> [LyricLine] {
        let timestamp = try! NSRegularExpression(pattern: #"\[(\d+):([0-5]?\d)(?:[\.:](\d{1,3}))?\]"#)
        let metadata = try! NSRegularExpression(pattern: #"\[[^\]]*\]"#)
        let offsetPattern = try! NSRegularExpression(pattern: #"\[offset:([+-]?\d+)\]"#, options: .caseInsensitive)
        let whole = source as NSString
        var offset = 0.0
        if let match = offsetPattern.firstMatch(in: source, range: NSRange(location: 0, length: whole.length)) {
            offset = (Double(whole.substring(with: match.range(at: 1))) ?? 0) / 1000
        }
        var rows: [(Double, String)] = []
        for row in source.components(separatedBy: .newlines) {
            let ns = row as NSString
            let range = NSRange(location: 0, length: ns.length)
            let text = metadata.stringByReplacingMatches(in: row, range: range, withTemplate: "").trimmingCharacters(in: .whitespaces)
            for match in timestamp.matches(in: row, range: range) {
                let minutes = Double(ns.substring(with: match.range(at: 1))) ?? 0
                let seconds = Double(ns.substring(with: match.range(at: 2))) ?? 0
                let fraction = match.range(at: 3).location == NSNotFound ? 0 : (Double("0." + ns.substring(with: match.range(at: 3))) ?? 0)
                rows.append((max(0, minutes * 60 + seconds + fraction + offset), text))
            }
        }
        return rows.enumerated().sorted { $0.element.0 == $1.element.0 ? $0.offset < $1.offset : $0.element.0 < $1.element.0 }.enumerated().map {
            LyricLine(id: $0.offset, time: $0.element.element.0, text: $0.element.element.1)
        }
    }
}

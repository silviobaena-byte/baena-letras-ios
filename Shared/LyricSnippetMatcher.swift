import Foundation

/// Estimates the beginning of a recognized passage, not an exact audio offset.
enum LyricSnippetMatcher {
    enum Result: Equatable {
        case matched(TimeInterval)
        case ambiguous
        case insufficient
        case notFound
    }

    static func words(_ text: String) -> [String] {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "’", with: "")
            .replacingOccurrences(of: "'", with: "")
        return folded.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }

    static func match(snippet: String, lines: [LyricLine]) -> Result {
        // Bound external input and reject short phrases that are easy to confuse.
        guard snippet.utf8.count <= 8_000, lines.count <= 5_000 else { return .insufficient }
        let query = words(snippet)
        guard query.count >= 8, query.count <= 500 else { return .insufficient }
        var tokens: [String] = []
        var owners: [Int] = []
        for (index, line) in lines.enumerated() {
            let row = words(line.text)
            tokens.append(contentsOf: row)
            owners.append(contentsOf: repeatElement(index, count: row.count))
        }
        guard tokens.count <= 50_000, tokens.count >= query.count else { return .notFound }
        var times: [TimeInterval] = []
        for start in 0...(tokens.count - query.count) {
            guard tokens[start] == query[0] else { continue }
            guard query.indices.allSatisfy({ tokens[start + $0] == query[$0] }) else { continue }
            let first = owners[start]
            let last = owners[start + query.count - 1]
            // At least two timed lines, and the passage must begin at a line boundary.
            guard last > first, start == 0 || owners[start - 1] != first else { continue }
            let time = lines[first].time
            guard time.isFinite, time >= 0 else { continue }
            if !times.contains(where: { abs($0 - time) < 0.01 }) { times.append(time) }
            if times.count > 1 { return .ambiguous }
        }
        guard let time = times.first else { return .notFound }
        return .matched(time)
    }

    static func estimatedPosition(time: TimeInterval, receivedAt: TimeInterval, now: TimeInterval, limit: TimeInterval) -> TimeInterval? {
        let elapsed = now - receivedAt
        guard time.isFinite, receivedAt.isFinite, now.isFinite, limit.isFinite,
              elapsed >= 0, elapsed <= 90, time >= 0, time + elapsed < limit else { return nil }
        return time + elapsed
    }
}

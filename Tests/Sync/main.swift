import Foundation

func expect(_ value: Bool, _ label: String) {
    precondition(value, label)
}
let source = "[00:00.00]Clouds are moving over hills\n[00:40.00]We found a little quiet garden\n[00:46.00]And watched the morning come alive\n[01:10.00]Another road begins today"
let lines = LRC.parse(source)
expect(LyricSnippetMatcher.match(snippet: "We found a little quiet garden\nAnd watched the morning come alive", lines: lines) == .matched(40), "unique passage away from zero")
expect(LyricSnippetMatcher.match(snippet: "WE FOUND a little quiet garden, and watched the morning come alive!", lines: lines) == .matched(40), "punctuation and line wrapping")
let repeated = LRC.parse(source + "\n[02:00.00]We found a little quiet garden\n[02:06.00]And watched the morning come alive")
expect(LyricSnippetMatcher.match(snippet: "We found a little quiet garden And watched the morning come alive", lines: repeated) == .ambiguous, "repeated chorus must not guess")
expect(LyricSnippetMatcher.match(snippet: "quiet garden", lines: lines) == .insufficient, "short phrase rejected")
expect(LyricSnippetMatcher.match(snippet: "A completely unrelated passage with many other words here", lines: lines) == .notFound, "different version rejected")
expect(LyricSnippetMatcher.match(snippet: "found a little quiet garden And watched the morning come alive", lines: lines) == .notFound, "partial first line rejected")
let accented = LRC.parse("[00:12.00]O coração encontrou uma nova manhã\n[00:18.00]E a canção começou outra vez")
expect(LyricSnippetMatcher.match(snippet: "O CORACAO encontrou uma nova manha e a cancao comecou outra vez", lines: accented) == .matched(12), "Portuguese accents")
expect(LyricSnippetMatcher.estimatedPosition(time: 40, receivedAt: 100, now: 105, limit: 180) == 45, "loading time included")
expect(LyricSnippetMatcher.estimatedPosition(time: 40, receivedAt: 100, now: 191, limit: 300) == nil, "stale recognition rejected")
expect(LyricSnippetMatcher.estimatedPosition(time: 170, receivedAt: 100, now: 115, limit: 180) == nil, "past end rejected")
expect(LyricSnippetMatcher.estimatedPosition(time: 40, receivedAt: 100, now: 99, limit: 180) == nil, "invalid clock rejected")
expect(LyricSnippetMatcher.match(snippet: String(repeating: "test ", count: 2000), lines: lines) == .insufficient, "oversized input")
print("Sincronização por trecho: testes concluídos.")

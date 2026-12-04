import Foundation

func item(_ id: String, compensation: Double = 0) -> SavedLyric {
    SavedLyric(id: id, title: "Canção", artist: "Artista", album: "Versão", duration: 120, lrc: "[00:00]Teste", compensation: compensation)
}
let key = SavedLyricsLibrary.key(title: "  CANÇÃO ", artist: " Artista\n")
precondition(key == SavedLyricsLibrary.key(title: "canção", artist: "artista"))
precondition(SavedLyricsLibrary.key(title: "A|B", artist: "C") != SavedLyricsLibrary.key(title: "A", artist: "B|C"))
var library = SavedLyricsLibrary()
library.remember(item(key))
precondition(library.find(title: "Canção", artist: "Artista") != nil)
library.setCompensation(id: key, value: 2.3)
precondition(library.find(title: "Canção", artist: "Artista")?.compensation == 2.3)
library.remember(item(key, compensation: 40))
precondition(library.entries.count == 1 && library.entries[0].compensation == 10)
let data = try JSONEncoder().encode(library)
let restored = try JSONDecoder().decode(SavedLyricsLibrary.self, from: data)
precondition(restored.entries[0].compensation == 10)
for i in 0..<25 { library.remember(item(String(i))) }
precondition(library.entries.count == 20 && library.entries.first?.id == "24")
library.remove(id: "24")
precondition(library.entries.count == 19)
print("PASS: normalização, chaves distintas, escolha salva, compensação, persistência, limite e remoção")

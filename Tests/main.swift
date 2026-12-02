import Foundation

let multiple = LRC.parse("[00:01.50][00:03.00]Teste")
precondition(multiple.count == 2)
precondition(multiple[0].time == 1.5)
precondition(multiple[1].time == 3)
precondition(multiple[0].text == "Teste")
let offset = LRC.parse("[offset:-500]\n[00:01.00]Texto")
precondition(offset.first?.time == 0.5)
precondition(LRC.parse("[00:20.00]B\n[00:02.00]A").first?.text == "A")
precondition(LRC.parse("Sem tempos").isEmpty)
precondition(LRC.parse("[00:02.00]Ação 🎵").first?.text == "Ação 🎵")
print("PASS: tempos, múltiplas marcações, offset, ordenação, entrada inválida e Unicode")

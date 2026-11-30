import Foundation

// Pure Telex engine: raw keystrokes of ONE word -> Vietnamese text.
// shortcut: no revert for aa/ow/dd (aaa), no spell check beyond final-consonant rule, no VNI;
// upgrade when users complain about English words being mangled (toggle with ⌃⌥Space meanwhile).

private struct Unit { var base: Character; var upper: Bool; var shape: String }

private let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]
private let toneMarks: [Character: String] = ["f": "\u{300}", "s": "\u{301}", "r": "\u{309}", "x": "\u{303}", "j": "\u{323}"]
private let endings: Set<String> = ["", "c", "ch", "m", "n", "ng", "nh", "p", "t"]
private let circumflex = "\u{302}", breve = "\u{306}", horn = "\u{31B}"

private func lastVowel(_ u: [Unit]) -> Int? { u.lastIndex { vowels.contains($0.base) } }

// Tone/w keys only count when what follows the last vowel is a legal Vietnamese ending ("kids" stays "kids").
private func endingOK(_ u: [Unit]) -> Bool {
    guard let i = lastVowel(u) else { return true }
    return endings.contains(String(u[(i + 1)...].map { $0.base }))
}

private func toneIndex(_ u: [Unit]) -> Int? {
    guard let end = lastVowel(u) else { return nil }
    var v = [end]
    while let f = v.first, f > 0, vowels.contains(u[f - 1].base) { v.insert(f - 1, at: 0) }
    // "qu" and "gi" + vowel: the u / i is a consonant
    if v.count > 1, let f = v.first, f > 0,
       (u[f].base == "u" && u[f - 1].base == "q") || (u[f].base == "i" && u[f - 1].base == "g") { v.removeFirst() }
    if let s = v.last(where: { !u[$0].shape.isEmpty }) { return s }
    if v.count == 1 { return v[0] }
    if v.count == 2 {
        let pair = String(u[v[0]].base) + String(u[v[1]].base)
        return (end < u.count - 1 || ["oa", "oe", "uy"].contains(pair)) ? v[1] : v[0]
    }
    return v[1]
}

func telex(_ raw: String) -> String {
    var u: [Unit] = []
    var tone = ""
    for ch in raw {
        let c = Character(ch.lowercased()), up = ch.isUppercase
        let lit = Unit(base: c, upper: up, shape: "")
        if let t = toneMarks[c], lastVowel(u) != nil, endingOK(u) {
            if tone == t { tone = ""; u.append(lit) } else { tone = t }  // same key twice = undo
        } else if c == "z", !tone.isEmpty {
            tone = ""
        } else if c == "d", let l = u.last, l.base == "d" {
            u[u.count - 1].base = "đ"
        } else if "aeo".contains(c), let l = u.last, l.base == c, l.shape.isEmpty {
            u[u.count - 1].shape = circumflex
        } else if c == "w" {
            if let i = lastVowel(u), endingOK(u) {
                let b = u[i].base
                if b == "o", i > 0, u[i - 1].base == "u", !(i > 1 && u[i - 2].base == "q") {
                    u[i - 1].shape = horn; u[i].shape = horn  // ươ
                } else if b == "a" { u[i].shape = breve }
                else if b == "o" || b == "u" { u[i].shape = horn }
                else { u.append(lit) }
            } else if lastVowel(u) == nil {
                u.append(Unit(base: "u", upper: up, shape: horn))  // lone w -> ư
            } else { u.append(lit) }
        } else {
            u.append(lit)
        }
    }
    let ti = tone.isEmpty ? nil : toneIndex(u)
    var out = ""
    for (i, x) in u.enumerated() {
        let s = (String(x.base) + x.shape + (i == ti ? tone : "")).precomposedStringWithCanonicalMapping
        out += x.upper ? s.uppercased() : s
    }
    return out
}

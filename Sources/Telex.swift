import Foundation

// Pure Telex engine: raw keystrokes of ONE word -> Vietnamese text.
// shortcut: no revert for aa/ow/dd (aaa), no spell check beyond final-consonant rule, no VNI;
// upgrade when users complain about English words being mangled (toggle with ⌃⌥Space meanwhile).

private struct Unit { var base: Character; var upper: Bool; var shape: String }

var oldToneStyle = false  // false: hoà, khoẻ, nguỵ  true: hòa, khỏe, ngụy

var bracketKeys = false  // option: [ -> ơ, ] -> ư (Shift: Ơ, Ư), same as Unikey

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

// Which vowel a/e/o typed now should turn into â/ê/ô: the matching one in the last vowel cluster,
// if it is the last vowel or sits before y/u/i in a valid pair (ây, âu, êu, ôi).
private func circumflexTarget(_ u: [Unit], _ c: Character) -> Int? {
    guard "aeo".contains(c), let e = lastVowel(u), endingOK(u) else { return nil }
    var s = e
    while s > 0, vowels.contains(u[s - 1].base) { s -= 1 }
    return (s...e).last { i in
        u[i].base == c && u[i].shape.isEmpty
            && (i == e || ["ay", "au", "eu", "oi"].contains(String(c) + String(u[i + 1].base)))
    }
}

// Indices of the last vowel cluster; the u of "qu" and the i of "gi" count as consonants.
private func vowelRun(_ u: [Unit]) -> [Int]? {
    guard let end = lastVowel(u) else { return nil }
    var v = [end]
    while let f = v.first, f > 0, vowels.contains(u[f - 1].base) { v.insert(f - 1, at: 0) }
    if v.count > 1, let f = v.first, f > 0,
       (u[f].base == "u" && u[f - 1].base == "q") || (u[f].base == "i" && u[f - 1].base == "g") { v.removeFirst() }
    return v
}

private let initials: Set<String> = ["", "b", "c", "ch", "d", "đ", "g", "gh", "gi", "h", "k", "kh", "l", "m", "n", "ng", "ngh",
                                      "nh", "p", "ph", "q", "qu", "r", "s", "t", "th", "tr", "v", "x"]
private let clusters: Set<String> = ["a", "e", "i", "o", "u", "y", "ai", "ao", "au", "ay", "eo", "eu", "ia", "ie", "iu", "oa", "oe",
                                     "oi", "ua", "ue", "ui", "uo", "uu", "uy", "ya", "ye", "oai", "oay", "oeo", "oao", "uai", "uay",
                                     "uoi", "uou", "uya", "uye", "uyu", "ieu", "yeu", "ueu"]

// Tone keys only apply to a plausible Vietnamese syllable, so "clear" and "first" stay as typed.
private func spellOK(_ u: [Unit]) -> Bool {
    guard let v = vowelRun(u), let f = v.first else { return true }
    return initials.contains(String(u[..<f].map { $0.base })) && clusters.contains(String(v.map { u[$0].base }))
}

private func toneIndex(_ u: [Unit]) -> Int? {
    guard let end = lastVowel(u), let v = vowelRun(u) else { return nil }
    if let s = v.last(where: { !u[$0].shape.isEmpty }) { return s }
    if v.count == 1 { return v[0] }
    if v.count == 2 {
        let pair = String(u[v[0]].base) + String(u[v[1]].base)
        return (end < u.count - 1 || (!oldToneStyle && ["oa", "oe", "uy"].contains(pair))) ? v[1] : v[0]
    }
    return v[1]
}

func telex(_ raw: String) -> String {
    var u: [Unit] = []
    var tone = ""
    var lastW: (idx: [Int], created: Bool, key: Character)?  // what the previous w/[/] changed, so a repeat can undo it
    for ch in raw {
        let prevW = lastW
        lastW = nil
        let c = Character(ch.lowercased()), up = ch.isUppercase
        let lit = Unit(base: c, upper: up, shape: "")
        if bracketKeys, "[]{}".contains(ch) {
            // [ = ơ, ] = ư. After a word they act like w on its o/u (mua] -> mưa); pressed twice they type themselves.
            let key: Character = "[{".contains(ch) ? "[" : "]"
            let base: Character = key == "[" ? "o" : "u"
            if let p = prevW, p.key == key {
                if p.created { u.removeLast() } else { for i in p.idx { u[i].shape = "" } }
                u.append(Unit(base: ch, upper: false, shape: ""))
            } else if u.last?.base == ch {
                u.append(Unit(base: ch, upper: false, shape: ""))
            } else if let e = lastVowel(u), endingOK(u), let i = {
                var s = e
                while s > 0, vowels.contains(u[s - 1].base) { s -= 1 }
                return (s...e).last { u[$0].base == base && u[$0].shape.isEmpty && !(base == "u" && $0 > 0 && u[$0 - 1].base == "q") }
            }() {
                u[i].shape = horn; lastW = ([i], false, key)
            } else {
                u.append(Unit(base: base, upper: "{}".contains(ch), shape: horn)); lastW = ([u.count - 1], true, key)
            }
            continue
        }
        if let t = toneMarks[c], lastVowel(u) != nil, endingOK(u), spellOK(u) {
            if tone == t { tone = ""; u.append(lit) } else { tone = t }  // same key twice = undo
        } else if c == "z", !tone.isEmpty {
            tone = ""
        } else if c == "d", let l = u.last, l.base == "d" {
            u[u.count - 1].base = "đ"
        } else if c == "d", u.count > 1, u[0].base == "d", lastVowel(u) != nil, endingOK(u) {
            u[0].base = "đ"  // d typed at the end of the word reaches back to the initial d: dây + d -> đây
        } else if let i = circumflexTarget(u, c) {
            u[i].shape = circumflex  // reaches back over other letters: nhán + a -> nhấn, đay + a -> đây
        } else if c == "w" {
            if let p = prevW, p.key == "w" {  // ww = undo, leaving one literal w ("windows" = wwindows)
                if p.created { u.removeLast() } else { for i in p.idx { u[i].shape = "" } }
                u.append(lit)
            } else if let e = lastVowel(u), endingOK(u) {
                var s = e
                while s > 0, vowels.contains(u[s - 1].base) { s -= 1 }
                let cluster = Array(s...e)
                // a "u" right after "q" is a consonant, so qua+w stays quă
                let freeU = { (i: Int) in u[i].base == "u" && !(i > 0 && u[i - 1].base == "q") }
                if let i = cluster.dropLast().first(where: { freeU($0) && u[$0 + 1].base == "o" }) {
                    u[i].shape = horn; u[i + 1].shape = horn; lastW = ([i, i + 1], false, "w")  // ươ (ươi, ươu, ươc...)
                } else if let i = cluster.dropLast().first(where: { freeU($0) && u[$0 + 1].base == "a" }) {
                    u[i].shape = horn; lastW = ([i], false, "w")  // ưa
                } else if u[e].base == "a" {
                    u[e].shape = breve; lastW = ([e], false, "w")
                } else if let i = cluster.last(where: { "ou".contains(u[$0].base) }) {
                    u[i].shape = horn; lastW = ([i], false, "w")  // ơi, ưi...
                } else { u.append(lit) }
            } else if lastVowel(u) == nil, u.last?.base != "w" {
                u.append(Unit(base: "u", upper: up, shape: horn))  // lone w -> ư
                lastW = ([u.count - 1], true, "w")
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

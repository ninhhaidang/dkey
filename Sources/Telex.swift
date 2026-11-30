import Foundation

// Pure Telex engine: raw keystrokes of ONE word -> Vietnamese text.
// Follows docs/telex-spec.md: repeat-to-revert (aaa, ass, ww) freezes the rest of the word, so does a word that can no
// longer become a valid syllable; w by pair rules; final c/ch/k/t take only sắc/nặng; shouldRestore() and rawKeys() cover §6/§7.
// shortcut: no VNI, no English dictionary (valid-looking words like "test" become "tét"); upgrade if users complain.

private struct Unit { var base: Character; var upper: Bool; var shape: String }

var oldToneStyle = false  // false: hoà, khoẻ, nguỵ  true: hòa, khỏe, ngụy

var bracketKeys = false  // option: [ -> ơ, ] -> ư (Shift: Ơ, Ư), same as Unikey

private let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]
private let toneMarks: [Character: String] = ["f": "\u{300}", "s": "\u{301}", "r": "\u{309}", "x": "\u{303}", "j": "\u{323}"]
private let endings: Set<String> = ["", "c", "ch", "k", "m", "n", "ng", "nh", "p", "t"]
private let circumflex = "\u{302}", breve = "\u{306}", horn = "\u{31B}"

private func lastVowel(_ u: [Unit]) -> Int? { u.lastIndex { vowels.contains($0.base) } }

// Tone/w keys only count when what follows the last vowel is a legal Vietnamese ending ("kids" stays "kids").
// Final k (Đắk Lắk) is typed after the tone, so no key reaches back over it: "asks" stays "asks".
private func endingOK(_ u: [Unit]) -> Bool { lastVowel(u) == nil || (tail(u) != "k" && endings.contains(tail(u))) }
private func tail(_ u: [Unit]) -> String { lastVowel(u).map { String(u[($0 + 1)...].map { $0.base }) } ?? "" }
// c, ch, k, t endings only take sắc or nặng ("chatf" stays as typed)
private func toneFits(_ u: [Unit], _ t: String) -> Bool { !["c", "ch", "k", "t"].contains(tail(u)) || t.isEmpty || t == toneMarks["s"] || t == toneMarks["j"] }

// Which vowel a/e/o typed now should turn into â/ê/ô: the matching one in the last vowel cluster,
// if it is the last vowel or sits before y/u/i in a valid pair (ây, âu, êu, ôi). marked: look for an existing â/ê/ô instead.
private func circumflexTarget(_ u: [Unit], _ c: Character, marked: Bool = false) -> Int? {
    guard "aeo".contains(c), let e = lastVowel(u), endingOK(u), let v = vowelRun(u) else { return nil }
    var s = e
    while s > 0, vowels.contains(u[s - 1].base) { s -= 1 }
    return (s...e).last { i in
        u[i].base == c && u[i].shape == (marked ? circumflex : "")
            && (i == e || ["ay", "au", "eu", "oi"].contains(String(c) + String(u[i + 1].base)))
            // â ê ô open the cluster or follow u (uâ uê uô), i/y (iê yê): tạo + o stays tạoo, not taộ
            && (i <= v[0] || u[i - 1].base == "u" || (c == "e" && "iy".contains(u[i - 1].base)))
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

// Can the word still become a valid syllable (complete: false), or is it one now (complete: true)?
private func syllable(_ u: [Unit], _ tone: String, complete: Bool) -> Bool {
    func ok(_ set: Set<String>, _ x: String) -> Bool { complete ? set.contains(x) : set.contains { $0.hasPrefix(x) } }
    let b = { (r: ArraySlice<Unit>) in String(r.map { $0.base }) }
    guard let v = vowelRun(u), let f = v.first else { return !complete && ok(initials, b(u[...])) }
    return initials.contains(b(u[..<f])) && ok(clusters, String(v.map { u[$0].base })) && ok(endings, tail(u)) && toneFits(u, tone)
}

// Which vowels a w turns into ă/ơ/ư (spec §3). After th only the o of uo is hooked, so thuở can be typed.
private func wTargets(_ u: [Unit], _ v: [Int]) -> [(Int, String)] {
    let cs = String(v.map { u[$0].base })
    if cs.hasPrefix("uo") {
        let thuo = v.count == 2 && v[1] == u.count - 1 && u[v[0]].shape.isEmpty && String(u[..<v[0]].map { $0.base }) == "th"
        return thuo ? [(v[1], horn)] : [(v[0], horn), (v[1], horn)]
    }
    switch cs {
    case "a": return [(v[0], breve)]
    case "o", "u", "ua", "ui", "uu", "oi": return [(v[0], horn)]
    case "oa": return [(v[1], breve)]
    default: return []
    }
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

private func engine(_ raw: String) -> (u: [Unit], tone: String, reverted: Bool, toneAt: Int?) {
    var u: [Unit] = []
    var tone = ""
    var frozen = false, reverted = false  // frozen: rest of the word is literal; reverted: user undid a transform on purpose
    var toneAt: Int?  // once frozen, literal letters must not move the tone: ỏo + oo = ỏooo, not oỏoo
    var lastW: (idx: [Int], created: Bool, key: Character)?  // what the previous w/[/] changed, so a repeat can undo it
    for ch in raw {
        let before = toneIndex(u)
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
        if frozen { u.append(lit); continue }
        if let t = toneMarks[c], lastVowel(u) != nil, endingOK(u), spellOK(u), toneFits(u, t) {
            if tone == t { tone = ""; u.append(lit); reverted = true } else { tone = t }  // same key twice = undo
        } else if c == "z", !tone.isEmpty {
            tone = ""
        } else if c == "d", let l = u.last, l.base == "d" {
            u[u.count - 1].base = "đ"
        } else if c == "d", u.last?.base == "đ" {
            u[u.count - 1].base = "d"; u.append(lit); reverted = true  // ddd = dd
        } else if c == "d", u.count > 1, u[0].base == "d", lastVowel(u) != nil, endingOK(u) {
            u[0].base = "đ"  // d typed at the end of the word reaches back to the initial d: dây + d -> đây
        } else if let i = circumflexTarget(u, c) {
            u[i].shape = circumflex  // reaches back over other letters: nhán + a -> nhấn, đay + a -> đây
        } else if let i = circumflexTarget(u, c, marked: true) {
            u[i].shape = ""; u.append(lit); reverted = true  // aaa = aa
        } else if c == "w" {
            if let p = prevW, p.key == "w" {  // ww = undo, leaving one literal w ("windows" = wwindows)
                if p.created { u.removeLast() } else { for i in p.idx { u[i].shape = "" } }
                u.append(lit); reverted = true
            } else if let v = vowelRun(u), endingOK(u), case let h = wTargets(u, v).filter({ u[$0.0].shape != $0.1 }), !h.isEmpty {
                for (i, shape) in h { u[i].shape = shape }
                lastW = (h.map { $0.0 }, false, "w")
            } else if lastVowel(u) == nil ? !"wkfjz".contains(u.last?.base ?? " ") : isGi(u) {
                u.append(Unit(base: "u", upper: up, shape: horn))  // lone w -> ư
                lastW = ([u.count - 1], true, "w")
            } else { u.append(lit) }
        } else {
            // n c i m p t u after ưo / uơ completes ươ (u: corpus wants thươu; spec §3 lists only n c i m p t) (dduwocj -> được, thuown -> thươn)
            if "ncimptu".contains(c), let v = vowelRun(u), v.count > 1, v.last == u.count - 1 {
                let a = v[v.count - 2], b = v[v.count - 1]
                if u[a].base == "u", u[b].base == "o", (u[a].shape == horn) != (u[b].shape == horn) { u[a].shape = horn; u[b].shape = horn }
            }
            u.append(lit)
        }
        if reverted || !syllable(u, tone, complete: false) { frozen = true; toneAt = before }
    }
    return (u, tone, reverted, toneAt)
}

private func isGi(_ u: [Unit]) -> Bool { u.count > 1 && u[u.count - 1].base == "i" && u[u.count - 2].base == "g" }

private func render(_ u: [Unit], _ tone: String, _ at: Int? = nil) -> String {
    let ti = tone.isEmpty ? nil : at ?? toneIndex(u)
    var out = ""
    for (i, x) in u.enumerated() {
        let s = (String(x.base) + x.shape + (i == ti ? tone : "")).precomposedStringWithCanonicalMapping
        out += x.upper ? s.uppercased() : s
    }
    return out
}

func telex(_ raw: String) -> String { let e = engine(raw); return render(e.u, e.tone, e.toneAt) }

// §6: at the end of a word, put the typed keys back when the shown word is not a valid syllable and the engine changed
// something. A deliberate revert (ass, wwindows) is what the user wanted, so it is not undone.
func shouldRestore(_ raw: String) -> Bool {
    let e = engine(raw)
    return !e.reverted && !syllable(e.u, e.tone, complete: true) && render(e.u, e.tone, e.toneAt) != raw
}

// §7: canonical Telex keys for text the engine can show, so telex(rawKeys(x)) == x ("" if none is found).
// Marks go in place (â = aa, ư = uw), the tone key at the end, else after the vowel; a revert is spelled by doubling a key.
func rawKeys(_ shown: String) -> String {
    let toneKey: [UInt32: String] = [0x300: "f", 0x301: "s", 0x309: "r", 0x303: "x", 0x323: "j"]
    var parts: [String] = [], tone = "", toneAt = -1
    for ch in shown {
        let d = Array(String(ch).decomposedStringWithCanonicalMapping.unicodeScalars)
        var p = String(d[0]), isD = false
        if p == "đ" || p == "Đ" { p = p == "đ" ? "d" : "D"; isD = true }
        if isD { p += "d" }
        for m in d.dropFirst() {
            if let t = toneKey[m.value] { tone = t; toneAt = parts.count }
            else { p += m.value == 0x302 ? p.lowercased() : "w" }  // circumflex doubles the letter; breve and horn are w
        }
        parts.append(p)
    }
    if parts.isEmpty { return "" }
    var cuts = [parts.count]
    if toneAt >= 0 {
        var e = toneAt + 1
        while e < parts.count, "aeiouy".contains(parts[e].lowercased().first!) { e += 1 }
        cuts += [e, toneAt + 1]
    }
    for cut in cuts {
        let cand = Array(parts[..<cut].joined() + tone + parts[cut...].joined())
        if telex(String(cand)) == shown { return String(cand) }
        for i in cand.indices {
            var one = cand; one.insert(cand[i], at: i + 1)
            if telex(String(one)) == shown { return String(one) }
        }
        for i in cand.indices { for j in i..<cand.count {
            var two = cand; two.insert(cand[j], at: j + 1); two.insert(cand[i], at: i + 1)
            if telex(String(two)) == shown { return String(two) }
        } }
    }
    return ""
}

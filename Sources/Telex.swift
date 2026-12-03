import Foundation

// Pure Vietnamese input engine: raw keystrokes of ONE word -> Vietnamese text.
// Supports EVKey's 5 input methods (Telex, VNI, Simple Telex 1, Simple Telex 2, Telex + VNI) and options
// (oldToneStyle, freeMark, spellCheck, allowFjwz, bracketKeys, bracketCaps).
// Follows docs/telex-spec.md: repeat-to-revert freezes the rest of the word; w/7/8 by pair rules; final c/ch/k/p/t take
// only sắc/nặng; shouldRestore() and rawKeys() cover §6/§7.

enum InputMethod: String, CaseIterable, Identifiable {
    case telex = "telex"
    case vni = "vni"
    case simpleTelex1 = "simpleTelex1"
    case simpleTelex2 = "simpleTelex2"
    case telexVni = "telexVni"

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .telex: return "Telex"
        case .vni: return "VNI"
        case .simpleTelex1: return "Simple Telex 1"
        case .simpleTelex2: return "Simple Telex 2"
        case .telexVni: return "Telex + VNI"
        }
    }
    var usesTelex: Bool { self != .vni }
    var usesVni: Bool { self == .vni || self == .telexVni }
    var usesBrackets: Bool { (self == .telex || self == .telexVni) && bracketKeys }
    var allowsLoneW: Bool { self == .telex || self == .telexVni || self == .simpleTelex2 }
    var allowsStartW: Bool { self == .telex || self == .telexVni }
}

private struct Unit { var base: Character; var upper: Bool; var shape: String; var fromW = false }

var inputMethod: InputMethod = .telex
var oldToneStyle = false  // false: hoà, khoẻ, nguỵ (EVKey default)  true: hòa, khỏe, ngụy
var freeMark = true       // true: bỏ dấu tự do (nhana -> nhân, dayd -> đay)  false: mũ/móc/đ chỉ đặt liền kề
var spellCheck = true     // true: kiểm tra chính tả tiếng Việt  false: bỏ dấu tự do cả từ không chuẩn chính tả
var allowFjwz = false     // true: cho phép f, j, w, z làm phụ âm đầu (fá, jì, zậy, wá)
var bracketKeys = false   // option: [ -> ơ, ] -> ư (Shift: Ơ, Ư) in Telex / Telex+VNI, same as Unikey/EVKey
var bracketCaps = false   // CapsLock active: flips [ -> Ơ, ] -> Ư while keeping literal [ / { on revert/restore

private let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]
private let telexTones: [Character: String] = ["f": "\u{300}", "s": "\u{301}", "r": "\u{309}", "x": "\u{303}", "j": "\u{323}"]
private let vniTones: [Character: String] = ["2": "\u{300}", "1": "\u{301}", "3": "\u{309}", "4": "\u{303}", "5": "\u{323}"]
private let endings: Set<String> = ["", "c", "ch", "k", "m", "n", "ng", "nh", "p", "t"]
private let circumflex = "\u{302}", breve = "\u{306}", horn = "\u{31B}"

private func toneMark(for c: Character) -> String? {
    if inputMethod.usesTelex, let t = telexTones[c] { return t }
    if inputMethod.usesVni, let t = vniTones[c] { return t }
    return nil
}
private func isRemoveToneKey(_ c: Character) -> Bool {
    (inputMethod.usesTelex && c == "z") || (inputMethod.usesVni && c == "0")
}

private func lastVowel(_ u: [Unit]) -> Int? { u.lastIndex { vowels.contains($0.base) } }

// Tone/w keys only count when what follows the last vowel is a legal Vietnamese ending ("kids" stays "kids").
// Final k (Đắk Lắk) is typed after the tone, so no key reaches back over it: "asks" stays "asks".
private func endingOK(_ u: [Unit]) -> Bool {
    if !spellCheck { return true }
    return lastVowel(u) == nil || (tail(u) != "k" && endings.contains(tail(u)))
}
private func tail(_ u: [Unit]) -> String { lastVowel(u).map { String(u[($0 + 1)...].map { $0.base }) } ?? "" }
// c, ch, k, p, t endings only take sắc or nặng ("chatf", "mapf", "april" stay as typed)
private func toneFits(_ u: [Unit], _ t: String) -> Bool {
    if !spellCheck { return true }
    return !["c", "ch", "k", "p", "t"].contains(tail(u)) || t.isEmpty || t == "\u{301}" || t == "\u{323}"
}

// Which vowel a/e/o typed now should turn into â/ê/ô: the matching one in the last vowel cluster,
// if it is the last vowel or sits before y/u/i in a valid pair (ây, âu, êu, ôi). Allows direct switching
// from ă/ơ/ươ to â/ô/uô (nhawa -> nhâ, towo -> tô, muwowngo -> muông). marked: look for an existing â/ê/ô instead.
private func circumflexTarget(_ u: [Unit], _ c: Character, marked: Bool = false) -> Int? {
    guard "aeo".contains(c), let e = lastVowel(u), endingOK(u), let v = vowelRun(u) else { return nil }
    var s = e
    while s > 0, vowels.contains(u[s - 1].base) { s -= 1 }
    return (s...e).last { i in
        guard freeMark || i == u.count - 1 else { return false }
        return u[i].base == c && (marked ? u[i].shape == circumflex : u[i].shape != circumflex)
            && (i == e || ["ay", "au", "eu", "oi"].contains(String(c) + String(u[i + 1].base)))
            // â ê ô open the cluster or follow u (uâ uê uô; ươ + o -> uô), i/y (iê yê): tạo + o stays tạoo, not taộ
            && (i <= v[0] || (u[i - 1].base == "u" && (u[i - 1].shape.isEmpty || (c == "o" && u[i].shape == horn && !u[i - 1].fromW))) || (c == "e" && "iy".contains(u[i - 1].base)))
    }
}

// Generic circumflex target for VNI '6' (matches whichever of e/o/a is legal in the last vowel cluster).
private func anyCircumflexTarget(_ u: [Unit], marked: Bool = false) -> Int? {
    for c: Character in ["e", "o", "a"] {
        if let i = circumflexTarget(u, c, marked: marked) { return i }
    }
    return nil
}

// Indices of the last vowel cluster; the u of "qu" and the i of "gi" count as consonants.
private func vowelRun(_ u: [Unit]) -> [Int]? {
    guard let end = lastVowel(u) else { return nil }
    var v = [end]
    while let f = v.first, f > 0, vowels.contains(u[f - 1].base) { v.insert(f - 1, at: 0) }
    if v.count > 1, let f = v.first, f > 0,
       (u[f].base == "u" && u[f - 1].base == "q" && u[v[1]].base != "u")
       || (u[f].base == "i" && u[f - 1].base == "g" && u[v[1]].base != "i") { v.removeFirst() }
    return v
}

private let baseInitials: Set<String> = ["", "b", "c", "ch", "d", "đ", "g", "gh", "gi", "h", "k", "kh", "l", "m", "n", "ng", "ngh",
                                         "nh", "p", "ph", "q", "qu", "r", "s", "t", "th", "tr", "v", "x"]
private let fjwzInitials: Set<String> = baseInitials.union(["f", "j", "w", "z"])
private var initials: Set<String> { allowFjwz ? fjwzInitials : baseInitials }
private let clusters: Set<String> = ["a", "e", "i", "o", "u", "y", "ai", "ao", "au", "ay", "eo", "eu", "ia", "ie", "iu", "oa", "oe",
                                     "oi", "oo", "ua", "ue", "ui", "uo", "uu", "uy", "ya", "ye", "oai", "oay", "oeo", "oao", "uai", "uay",
                                     "uoi", "uou", "uya", "uye", "uyu", "ieu", "yeu", "ueu"]

// Tone keys only apply to a plausible Vietnamese syllable, so "clear" and "first" stay as typed.
private func spellOK(_ u: [Unit]) -> Bool {
    if !spellCheck { return true }
    guard let v = vowelRun(u), let f = v.first else { return true }
    return initials.contains(String(u[..<f].map { $0.base })) && clusters.contains(String(v.map { u[$0].base }))
}

// Written rimes (vowels with their marks + final), the same list as Tests/Corpus.swift plus what follows qu/gi or no initial.
private let rimes: Set<String> = Set("""
    a ai ao au ay ac ach am an ang anh ap at  ă ăc ăm ăn ăng ăp ăt  â âc âm ân âng âp ât âu ây
    e eo ec em en eng ep et  ê êc êch êm ên êng ênh êp êt êu
    i ia ich im in inh ip it iu  iêc iêm iên iêng iêp iêt iêu
    o oc oi om on ong op ot ooc oong  ô ôc ôi ôm ôn ông ôp ôt  ơ ơi ơm ơn ơp ơt
    u uc ui um un ung up ut  ư ưa ưc ưi ưm ưn ưng ưp ưt ưu  y yêu yên yêm yêng yêt yp yt ynh ych
    ua uôc uôi uôm uôn uông uôt  ươ ươc ươi ươm ươn ương ươp ươt ươu
    oa oac oach oai oam oan oang oanh oao oap oat oay  oăc oăm oăn oăng oăp oăt  oe oec oech oem oen oeng oeo oep oet
    uy uych uynh uyp uyt uyu uya uyên uyêt  uân uâng uât uây  uê uêch uênh uêu  uơ
    """.split(whereSeparator: { $0 == " " || $0 == "\n" }).map { String($0).precomposedStringWithCanonicalMapping })

// Is the finished word a real rime? Catches what the base letters alone miss: we = ưe, use = úe, book = bôk, data = dât.
private func rimeOK(_ u: [Unit], _ v: [Int], _ tone: String) -> Bool {
    let nuc = v.map { String(u[$0].base) + u[$0].shape }.joined().precomposedStringWithCanonicalMapping
    let head = String(u[..<v[0]].map { $0.base }), fin = tail(u), front = "iyeê".contains(nuc.first!)
    if head == "ng" && front || ["gh", "ngh"].contains(head) && !"ieê".contains(nuc.first!) { return false }  // ngi(nx), gho(st)
    if fin == "k" { return rimes.contains(nuc + "c") && !nuc.contains { "âêô".contains($0) } }  // Đắk, Búk; not bôk
    if ["c", "ch", "p", "t"].contains(fin), tone != "\u{301}", tone != "\u{323}" { return false }  // dât, cỏp
    return rimes.contains(nuc + fin) || head == "gi" && rimes.contains("i" + nuc + fin)  // giêng, giết: the i is part of iê
}

// Can the word still become a valid syllable (complete: false), or is it one now (complete: true)?
private func syllable(_ u: [Unit], _ tone: String, complete: Bool) -> Bool {
    if !spellCheck { return true }
    func ok(_ set: Set<String>, _ x: String) -> Bool { complete ? set.contains(x) : set.contains { $0.hasPrefix(x) } }
    let b = { (r: ArraySlice<Unit>) in String(r.map { $0.base }) }
    guard let v = vowelRun(u), let f = v.first else { return !complete && ok(initials, b(u[...])) }
    let head = b(u[..<f])
    return initials.contains(head) && ok(clusters, String(v.map { u[$0].base })) && ok(endings, tail(u)) && toneFits(u, tone)
        && (!complete || (head != "q" && rimeOK(u, v, tone)))  // q alone is only half of qu
}

// Which vowels a w (or VNI 7/8) turns into ă/ơ/ư (spec §3). After h/th only the o of uo is hooked, so huơ and thuở can be typed.
private func wTargets(_ u: [Unit], _ v: [Int], onlyShape: String? = nil) -> [(Int, String)] {
    if v[0] == 1, u[0].base == "q", u[1].base == "u" { return [] }  // quw / quuw stays literal; quow -> quơ (v[0] == 2)
    let cs = String(v.map { u[$0].base })
    let rawTargets: [(Int, String)]
    if cs.hasPrefix("uo") {
        let uoOnlyO = v.count == 2 && v[1] == u.count - 1 && u[v[0]].shape.isEmpty && ["h", "th"].contains(String(u[..<v[0]].map { $0.base }))
        rawTargets = uoOnlyO ? [(v[1], horn)] : [(v[0], horn), (v[1], horn)]
    } else {
        switch cs {
        case "a": rawTargets = [(v[0], breve)]
        case "o", "u", "ua", "ui", "uu", "oi": rawTargets = [(v[0], horn)]
        case "oa": rawTargets = [(v[1], breve)]
        default: rawTargets = []
        }
    }
    guard let onlyShape else { return rawTargets }
    return rawTargets.filter { $0.1 == onlyShape }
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

private func engine(_ raw: String) -> (u: [Unit], tone: String, reverted: Bool, toneAt: Int?, undoneAt: Int?, midUndoAt: Int?) {
    var u: [Unit] = []
    var tone = ""
    var frozen = false, reverted = false  // frozen: rest of the word is literal; reverted: user undid a transform on purpose
    var toneAt: Int?  // once frozen, literal letters must not move the tone: ỏo + oo = ỏooo, not oỏoo
    var undoneAt: Int?  // index of the literal letter left by undoing a tone or reach-back đ (mess -> mes, daddy -> dad)
    var midUndoAt: Int?  // index after a reach-back circumflex undo across a consonant (cocoon -> coco + n -> restore)
    var lastW: (idx: [Int], created: Bool, key: Character)?  // what the previous w/7/8/[/] changed, so a repeat can undo it
    for ch in raw {
        var before = toneIndex(u)
        let prevW = lastW
        lastW = nil
        let c = Character(ch.lowercased()), up = ch.isUppercase
        let lit = Unit(base: c, upper: up, shape: "")
        if frozen { u.append(lit); continue }
        if inputMethod.usesBrackets, "[]{}".contains(ch) {
            // [ = ơ, ] = ư. After a word they act like w on its o/u (mua] -> mưa); pressed twice they type themselves.
            let key: Character = "[{".contains(ch) ? "[" : "]"
            let base: Character = key == "[" ? "o" : "u"
            if let p = prevW, p.key == key {
                // [[ types [; Shift on the second press, or on a first press that made Ơ/Ư (without CapsLock), gives {
                let upper = (p.created ? (u.removeLast().upper != bracketCaps) : false) || "{}".contains(ch)
                if !p.created { for i in p.idx { u[i].shape = "" } }
                let keyCh: Character = upper ? (key == "[" ? "{" : "}") : key
                toneAt = toneIndex(u)  // measured without the ơ/ư just removed (bajn[[ = bạn[)
                u.append(Unit(base: keyCh, upper: false, shape: "")); reverted = true; frozen = true
            } else if let e = lastVowel(u), endingOK(u), (freeMark || e == u.count - 1), let i = {
                var s = e
                while s > 0, vowels.contains(u[s - 1].base) { s -= 1 }
                return (s...e).last { u[$0].base == base && u[$0].shape.isEmpty && !(base == "u" && $0 > 0 && u[$0 - 1].base == "q") }
            }() {
                u[i].shape = horn; lastW = ([i], false, key)
            } else {
                u.append(Unit(base: base, upper: "{}".contains(ch) != bracketCaps, shape: horn)); lastW = ([u.count - 1], true, key)
            }
            continue
        }
        let isDKey = (inputMethod.usesTelex && c == "d") || (inputMethod.usesVni && c == "9")
        let isVniRoof = inputMethod.usesVni && c == "6"
        let isVniHook = inputMethod.usesVni && (c == "7" || c == "8")

        if let t = toneMark(for: c), lastVowel(u) != nil, endingOK(u), spellOK(u), toneFits(u, t) {
            if tone == t { tone = ""; undoneAt = u.count; u.append(lit); reverted = true } else { tone = t }  // same key twice = undo
        } else if isRemoveToneKey(c), !tone.isEmpty {
            tone = ""
        } else if isDKey, let l = u.last, l.base == "d" {
            u[u.count - 1].base = "đ"
        } else if isDKey, u.last?.base == "đ" {
            u[u.count - 1].base = "d"; u.append(lit); reverted = true  // ddd = dd, d99 = d9
        } else if isDKey, freeMark, u.count > 1, u[0].base == "d", lastVowel(u) != nil, endingOK(u) {
            u[0].base = "đ"  // d/9 typed at the end of the word reaches back to the initial d: dây + d -> đây
        } else if isDKey, freeMark, u.count > 1, u[0].base == "đ", lastVowel(u) != nil, endingOK(u) {
            u[0].base = "d"; undoneAt = u.count; u.append(lit); reverted = true  // didd = did, daydd = dayd
        } else if inputMethod.usesTelex, let i = circumflexTarget(u, c) {
            u[i].shape = circumflex  // reaches back over other letters: nhán + a -> nhấn, đay + a -> đây
            if c == "o", i > 0, u[i - 1].base == "u", u[i - 1].shape == horn { u[i - 1].shape = "" }  // ươ + o -> uô
        } else if inputMethod.usesTelex, let i = circumflexTarget(u, c, marked: true) {
            let overConsonant = u[(i + 1)...].contains { !vowels.contains($0.base) }
            u[i].shape = ""; u.append(lit); reverted = true  // aaa = aa
            if overConsonant { midUndoAt = u.count }
        } else if isVniRoof, let i = anyCircumflexTarget(u) {
            u[i].shape = circumflex
            if u[i].base == "o", i > 0, u[i - 1].base == "u", u[i - 1].shape == horn { u[i - 1].shape = "" }  // ươ + 6 -> uô
        } else if isVniRoof, let i = anyCircumflexTarget(u, marked: true) {
            let overConsonant = u[(i + 1)...].contains { !vowels.contains($0.base) }
            u[i].shape = ""; u.append(lit); reverted = true  // a66 = a6
            if overConsonant { midUndoAt = u.count }
        } else if isVniHook {
            let wantShape = c == "7" ? horn : breve
            if let p = prevW, p.key == c {
                for i in p.idx { u[i].shape = "" }
                u.append(lit); reverted = true  // o77 = o7, a88 = a8
            } else if let v = vowelRun(u), endingOK(u), (freeMark || v.last == u.count - 1),
                      case let t = wTargets(u, v, onlyShape: wantShape), !t.isEmpty {
                let h = t.filter { u[$0.0].shape != $0.1 }
                if !h.isEmpty {
                    for (i, shape) in h { u[i].shape = shape }
                    lastW = (t.map { $0.0 }, false, c)
                } else {
                    for (i, _) in t { u[i].shape = "" }
                    u.append(lit); reverted = true  // mo7n7 -> mon7, ma8t8 -> mat8
                }
            } else {
                u.append(lit)
            }
        } else if inputMethod.usesTelex, c == "w" {
            if let p = prevW, p.key == "w" {  // ww = undo, leaving one literal w ("windows" = wwindows)
                var l = lit
                if p.created { l.upper = u.removeLast().upper || up; before = toneIndex(u) } else { for i in p.idx { u[i].shape = "" } }  // Ww = W; gisww = gíw
                u.append(l)
                // With allowFjwz, leading ww produces valid initial consonant w without freezing (wwas -> wá)
                if !(allowFjwz && p.created && u.count == 1) { reverted = true }
            } else if let v = vowelRun(u), endingOK(u), (freeMark || v.last == u.count - 1),
                      case let t = wTargets(u, v), case let h = t.filter({ u[$0.0].shape != $0.1 }), !h.isEmpty {
                for (i, shape) in h { u[i].shape = shape }
                lastW = (t.map { $0.0 }.filter { !u[$0].fromW }, false, "w")  // dduwoww undoes both horns (đuow), without turning lone w into u
            } else if inputMethod.allowsLoneW,
                      (lastVowel(u) == nil ? ((!u.isEmpty || inputMethod.allowsStartW) && !"wkfjzq".contains(u.last?.base ?? " ") && !["gh", "ngh"].contains(String(u.map { $0.base }))) : isGi(u)) {
                u.append(Unit(base: "u", upper: up, shape: horn, fromW: true))  // lone w -> ư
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
    return (u, tone, reverted, toneAt, undoneAt, midUndoAt)
}

private func isGi(_ u: [Unit]) -> Bool { u.count == 2 && u[0].base == "g" && u[1].base == "i" }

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
// something. A deliberate revert (ass, boss, wwindows) is what the user wanted, so it is not undone; but a revert inside an
// English word is not deliberate: one that still shows Vietnamese marks (express = êps) or an undone tone with a vowel
// after it (message = mesage, office = ofice).
func shouldRestore(_ raw: String) -> Bool {
    if !spellCheck { return false }
    let e = engine(raw)
    if e.reverted, inputMethod.usesBrackets, raw.contains(where: { "[]{}".contains($0) }) { return false }  // [[ = [ is always meant
    if e.reverted {
        let marked = !e.tone.isEmpty || e.u.contains { !$0.shape.isEmpty || $0.base == "đ" }
        // mixed case (InSSAR, iOSS) is typed on purpose, so its undo is too; message/Message/MESSAGE still restore
        let mixedCase = raw.firstIndex(where: \.isLowercase).map { raw[$0...].contains(where: \.isUppercase) } ?? false
        let extraAfterUndo = !mixedCase && ((e.undoneAt.map { i in e.u[i...].contains { vowels.contains($0.base) } } ?? false)
            || (e.midUndoAt.map { $0 < e.u.count } ?? false))
        if !marked && !extraAfterUndo { return false }
    }
    // đ alone (50.000 đ) and abbreviations starting with đ + consonant or ALL CAPS (đm, đc, Đc, ĐN, ĐHQG, ĐHY) are meant
    if e.u.first?.base == "đ", e.u.count == 1 || !vowels.contains(e.u[1].base) || e.u.allSatisfy({ $0.upper }) { return false }
    return !syllable(e.u, e.tone, complete: true) && render(e.u, e.tone, e.toneAt) != raw
}

// §7: canonical keys for text the engine can show, so telex(rawKeys(x)) == x ("" if none is found).
// Supports all input methods (Telex / Simple Telex / VNI / Telex+VNI).
func rawKeys(_ shown: String) -> String {
    let vniOnly = inputMethod == .vni
    let toneKey: [UInt32: String] = vniOnly
        ? [0x300: "2", 0x301: "1", 0x309: "3", 0x303: "4", 0x323: "5"]
        : [0x300: "f", 0x301: "s", 0x309: "r", 0x303: "x", 0x323: "j"]
    var parts: [String] = [], tone = "", toneAt = -1
    for ch in shown {
        let d = Array(String(ch).decomposedStringWithCanonicalMapping.unicodeScalars)
        var p = String(d[0]), isD = false
        if p == "đ" || p == "Đ" { p = p == "đ" ? "d" : "D"; isD = true }
        if isD { p += vniOnly ? "9" : "d" }
        for m in d.dropFirst() {
            if let t = toneKey[m.value] { tone = t; toneAt = parts.count }
            else if vniOnly {
                p += m.value == 0x302 ? "6" : m.value == 0x306 ? "8" : "7"
            } else {
                p += m.value == 0x302 ? p.lowercased() : "w"  // circumflex doubles the letter; breve and horn are w
            }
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
        if cand.count > 12 { continue }  // two inserted keys cost O(n³) telex calls, and no Vietnamese syllable is this long
        for i in cand.indices { for j in i..<cand.count {
            var two = cand; two.insert(cand[j], at: j + 1); two.insert(cand[i], at: i + 1)
            if telex(String(two)) == shown { return String(two) }
        } }
    }
    return ""
}

// Backspace can leave a tone where the engine never puts it (old style: hoán ⌫ = hoá, the engine shows hóa).
// Keys for the same letters and tone at the engine's position, so editing goes on (hoá ⌫ f = hòa); nil if there is none.
func retone(_ x: String) -> String? {
    let vniOnly = inputMethod == .vni
    let toneKey: [UInt32: String] = vniOnly
        ? [0x300: "2", 0x301: "1", 0x309: "3", 0x303: "4", 0x323: "5"]
        : [0x300: "f", 0x301: "s", 0x309: "r", 0x303: "x", 0x323: "j"]
    var key = ""
    let plain = String(String.UnicodeScalarView(x.decomposedStringWithCanonicalMapping.unicodeScalars.filter {
        if let k = toneKey[$0.value] { key = k; return false }
        return true
    })).precomposedStringWithCanonicalMapping
    let r = rawKeys(plain)
    guard !key.isEmpty, !r.isEmpty, telex(r) == plain else { return nil }
    let shown = telex(r + key)
    return shown != plain && shown.count == x.count ? r + key : nil
}

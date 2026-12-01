import Foundation

// Independent model of Vietnamese syllables. Deliberately shares nothing with Telex.swift.
// A syllable = head (written initial) + nucleus (vowels, with marks) + final + tone.

struct Case { var keys: String; var want: String; var label: String; var old = true; var br = false }

struct Syl {
    let head: String, nuc: String, fin: String, tone: Character?  // tone: s f r x j, nil = ngang
    func text(old: Bool) -> String {
        var v = Array(nuc)
        if let t = tone {
            let i = Corpus.tonePos(v, fin, old)
            v[i] = Character((String(v[i]) + Corpus.toneMark[t]!).precomposedStringWithCanonicalMapping)
        }
        return (head + String(v) + fin).precomposedStringWithCanonicalMapping
    }
    var plain: String { head + nuc + fin }
}

enum Corpus {
    static let toneMark: [Character: String] = ["s": "\u{301}", "f": "\u{300}", "r": "\u{309}", "x": "\u{303}", "j": "\u{323}"]
    static let initials = ["", "b", "c", "ch", "d", "đ", "g", "gh", "gi", "h", "k", "kh", "l", "m", "n", "ng", "ngh", "nh", "p", "ph",
                           "qu", "r", "s", "t", "th", "tr", "v", "x"]
    // Hand-written rimes: nucleus + final.
    static let rimeText = """
    a ai ao au ay ac ach am an ang anh ap at  ăc ăm ăn ăng ăp ăt  âc âm ân âng âp ât âu ây
    e eo ec em en eng ep et  ê êch êm ên ênh êp êt êu
    i ia ich im in inh ip it iu  iêc iêm iên iêng iêp iêt iêu
    o oc oi om on ong op ot  ô ôc ôi ôm ôn ông ôp ôt  ơ ơi ơm ơn ơp ơt
    u uc ui um un ung up ut  ư ưa ưc ưi ưng ưt ưu  y
    ua uôc uôi uôm uôn uông uôt  ươc ươi ươm ươn ương ươp ươt ươu
    oa oac oach oai oam oan oang oanh oat oay  oăc oăm oăn oăng oăt  oe oem oen oeo oet
    uy uych uynh uyt uyu uya uyên uyêt  uân uât uây  uê uêch uênh  uơ
    """
    static let rimes: [(nuc: String, fin: String)] = rimeText.split(whereSeparator: { $0 == " " || $0 == "\n" }).map { r in
        let s = String(r)
        for f in ["ch", "ng", "nh", "c", "m", "n", "p", "t"] where s.hasSuffix(f) && s.count > f.count {
            return (String(s.dropLast(f.count)), f)
        }
        return (s, "")
    }
    // Rimes only some initials take.
    static let only: [String: [String]] = ["uya": ["kh"], "uyu": ["kh"], "uơ": ["h", "th"], "y": ["", "h", "k", "l", "m", "n", "s", "t", "v"]]
    static let quPlain: Set<String> = ["a", "ai", "ao", "ay", "an", "ang", "anh", "ac", "ach", "at", "ăn", "ăng", "ăt", "ăc",
                                       "e", "eo", "en", "et", "i", "in", "inh", "it", "ôc"]

    /// Written head + nucleus for (initial, rime), or nil if not a Vietnamese syllable (modelled).
    static func combine(_ ini: String, _ nuc: String, _ fin: String) -> (String, String)? {
        let first = nuc.first!
        let front = "iyeê".contains(first)
        let uComp = ["uy", "uâ", "uê", "uơ", "oa", "oe", "oă"].contains { nuc.hasPrefix($0) }
        if ini == "qu" {  // q + u are one initial: "quy" = qu+y, "quân" = qu+ân, "quê" = qu+ê
            for p in ["uy", "uâ", "uê", "uơ"] where nuc.hasPrefix(p) && nuc != "uya" && nuc != "uyu" && fin != "ch" {
                return ("qu", String(nuc.dropFirst()))
            }
            return quPlain.contains(nuc + fin) ? ("qu", nuc) : nil
        }
        if let o = only[nuc], !o.contains(ini) { return nil }
        switch ini {
        case "":
            if nuc.hasPrefix("iê") { return ["iêu", "iên", "iêm", "iêt"].contains(nuc + fin) ? ("", "y" + nuc.dropFirst()) : nil }
            return (uComp && !nuc.hasPrefix("uy") && !nuc.hasPrefix("uê") && !nuc.hasPrefix("oa") && !nuc.hasPrefix("oe")) ? nil : ("", nuc)
        case "p": return nil  // loanword-only initial, covered by hand-written words
        case "k": return front ? ("k", nuc) : nil
        case "c", "g", "ng": if ini == "g" && nuc.hasPrefix("ươ") { return nil }; return front || (ini != "ng" && uComp) ? nil : (ini, nuc)
        case "gh", "ngh": return front && first != "y" ? (ini, nuc) : nil
        case "gi":
            if first == "i" && !nuc.hasPrefix("iê") && nuc != "ia" {  // gi + i collapses: gì, gìn
                return nuc == "i" && ["", "n", "m"].contains(fin) ? ("g", nuc) : nil
            }
            if front && first == "y" || nuc.hasPrefix("iê") || nuc == "ia" || uComp || (first == "u" && nuc != "u") { return nil }
            return ("gi", nuc)
        default: return (ini, nuc)
        }
    }

    static func tonePos(_ v: [Character], _ fin: String, _ old: Bool) -> Int {
        if let m = v.lastIndex(where: { "ăâêôơư".contains($0) }) { return m }
        if v.count == 1 { return 0 }
        if v.count == 3 || !fin.isEmpty { return 1 }
        return ["oa", "oe", "uy"].contains(String(v)) && !old ? 1 : 0
    }

    static var excluded = 0, total = 0
    static let syllables: [Syl] = {
        var out: [Syl] = []; var seen = Set<String>()
        for ini in initials { for (nuc, fin) in rimes {
            total += 1
            guard let (head, n) = combine(ini, nuc, fin) else { excluded += 1; continue }
            let tones: [Character?] = ["c", "ch", "p", "t"].contains(fin)
                ? ["s", "j"] : (nuc == "uya" ? [nil] : [nil, "s", "f", "r", "x", "j"])
            for t in tones {
                let s = Syl(head: head, nuc: n, fin: fin, tone: t)
                if seen.insert(s.text(old: true) + "|" + s.text(old: false) + "|" + s.plain).inserted { out.append(s) }
            }
        } }
        return out
    }()

    // Telex typing of a plain (toneless) string.
    static let inPlaceMap: [Character: String] = ["â": "aa", "ê": "ee", "ô": "oo", "ă": "aw", "ơ": "ow", "ư": "uw", "đ": "dd"]
    static let baseMap: [Character: Character] = ["â": "a", "ê": "e", "ô": "o", "ă": "a", "ơ": "o", "ư": "u", "đ": "d"]
    static let markKey: [Character: Character] = ["â": "a", "ê": "e", "ô": "o", "ă": "w", "ơ": "w", "ư": "w", "đ": "d"]
    static func inPlace(_ s: String) -> String { s.map { inPlaceMap[$0] ?? String($0) }.joined() }
    static func free(_ s: String) -> String {  // base letters first, then mark keys (vowel marks, then đ's d)
        var marks = "", d = ""
        var prev: Character = " "
        for c in s {
            if let k = markKey[c], !(c == "ơ" && prev == "ư") { if c == "đ" { d.append(k) } else { marks.append(k) } }
            prev = c
        }
        return String(s.map { baseMap[$0] ?? $0 }) + marks + d
    }

    static func cap(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    /// All keystroke variants for one syllable. `skipped` counts variants that do not apply.
    static func variants(_ s: Syl, old: Bool, skipped: inout [String: Int]) -> [Case] {
        let want = s.text(old: old), t = s.tone.map { String($0) } ?? ""
        let a = inPlace(s.head + s.nuc + s.fin) + t
        var out = [Case(keys: a, want: want, label: "in-place")]
        if s.fin.isEmpty || t.isEmpty { skipped["tone-before-final", default: 0] += 1 }
        else { out.append(Case(keys: inPlace(s.head + s.nuc) + t + inPlace(s.fin), want: want, label: "tone-after-vowel")) }
        let f = free(s.plain) + t
        let hasMark = f != s.plain + t
        if hasMark { out.append(Case(keys: f, want: want, label: "free-marks")) } else { skipped["free-marks (no marks)", default: 0] += 1 }
        if s.nuc.contains("ươ") { out.append(Case(keys: a.replacingOccurrences(of: "uwow", with: "uow"), want: want, label: "uow")) }
        else { skipped["uow (not ươ)", default: 0] += 1 }
        out.append(Case(keys: cap(a), want: cap(want), label: "Cap"))
        out.append(Case(keys: a.uppercased(), want: want.uppercased(), label: "CAPS"))
        if hasMark {
            out.append(Case(keys: cap(f), want: cap(want), label: "free-Cap"))
            out.append(Case(keys: f.uppercased(), want: want.uppercased(), label: "free-CAPS"))
        } else { skipped["free-Cap/CAPS (no marks)", default: 0] += 2 }
        return out.map { var c = $0; c.old = old; return c }
    }
}

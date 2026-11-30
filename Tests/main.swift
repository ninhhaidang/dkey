// Run: swiftc Sources/Telex.swift Tests/*.swift -o /tmp/dkey-test && /tmp/dkey-test
// Measures telex() against docs/telex-spec.md. Groups: corpus-old, corpus-new (generated), real words, english/revert, legacy.
import Foundation

func run(_ name: String, _ cases: [Case]) -> Int {
    var fails: [String] = [], per: [String: (p: Int, f: Int)] = [:]
    for c in cases {
        oldToneStyle = c.old; bracketKeys = c.br
        let got = telex(c.keys)
        var e = per[c.label] ?? (0, 0)
        if got == c.want { e.p += 1 } else { e.f += 1; fails.append("  [\(c.label)] \(c.keys): got \(got), want \(c.want)") }
        per[c.label] = e
    }
    print("== \(name): \(cases.count - fails.count) pass, \(fails.count) fail")
    print("   " + per.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value.p)/\($0.value.p + $0.value.f)" }.joined(separator: ", "))
    // spread the shown failures across labels so each failure kind is visible
    var shown = 0, seen: [String: Int] = [:]
    let all = ProcessInfo.processInfo.environment["ALL"] != nil  // ALL=1 prints every failure
    for f in fails where all || shown < 10 {
        let l = String(f.split(separator: "]")[0]); if !all, seen[l, default: 0] >= 3 { continue }
        seen[l, default: 0] += 1; shown += 1; print(f)
    }
    return fails.count
}

// Generator sanity: model must produce well-known words, and print a sample to eyeball.
let syls = Corpus.syllables
let newTexts = Set(syls.map { $0.text(old: false) })
for w in ["người", "trường", "nghiêng", "khuya", "quyền", "giường", "khuỷu", "thuở", "gì", "gìn", "quý", "giữa", "ngụy"] where !newTexts.contains(w) && !Set(syls.map { $0.text(old: true) }).contains(w) {
    print("GENERATOR MISSING \(w)"); exit(2)
}
print("model: \(syls.count) syllables; excluded \(Corpus.excluded) of \(Corpus.total) initial x rime pairs (impossible spellings, qu/gi/c-k/g-gh/ng-ngh rules)")
print("sample (old|new): " + stride(from: 0, to: syls.count, by: syls.count / 20).map { i in
    let o = syls[i].text(old: true), n = syls[i].text(old: false); return o == n ? o : "\(o)|\(n)" }.joined(separator: " "))

var bad = 0
for old in [true, false] {
    var skipped: [String: Int] = [:], cases: [Case] = []
    for s in syls { cases += Corpus.variants(s, old: old, skipped: &skipped) }
    if old { print("skipped variants: " + skipped.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")) }
    bad += run(old ? "corpus-old" : "corpus-new", cases)
}
bad += run("real words", realWords.map { var c = $0; c.old = true; return c }
    + stylePairs.flatMap { [Case(keys: $0.0, want: $0.1, label: "style-old", old: true), Case(keys: $0.0, want: $0.2, label: "style-new", old: false)] })
bad += run("english/revert", englishCases.map { Case(keys: $0, want: $1, label: "english") })
bad += run("legacy", legacyCases)

// Restore decision (spec §6): invalid at the end of the word AND the engine changed something.
var restoreBad = 0
for (k, want) in [("window", true), ("windows", true), ("google", true), ("text", true), ("first", false), ("test", false), ("boss", false),
                  ("bosss", false), ("wwindows", false), ("ask", false), ("vieetj", false), ("users", false), ("clear", false), ("tieengs", false), ("asks", true), ("Ddawsk", false)]
where shouldRestore(k) != want { restoreBad += 1; print("  [restore] \(k): got \(!want), want \(want)") }
print("== restore: \(restoreBad == 0 ? "ok" : "\(restoreBad) fail")")
bad += restoreBad

// raw(x) (spec §7): telex(rawKeys(x)) == x for every syllable and every prefix of it (what Backspace leaves on screen).
// A prefix the engine can never show is skipped but counted: same letters, same tone, but the engine puts that tone on another
// vowel (e.g. "oá" is a prefix of "oán", yet "oa"+sắc shows "óa" in old style, "oá" only exists with a final consonant).
let toneScalars: [UInt32: String] = [0x300: "f", 0x301: "s", 0x309: "r", 0x303: "x", 0x323: "j"]
func stripTone(_ x: String) -> (String, String) {
    var key = ""
    let t = String(String.UnicodeScalarView(x.decomposedStringWithCanonicalMapping.unicodeScalars.filter { m in
        if let k = toneScalars[m.value] { key = k; return false }
        return true
    })).precomposedStringWithCanonicalMapping
    return (t, key)
}
var rawBad = 0, rawTotal = 0, unreachable = 0
for old in [true, false] {
    oldToneStyle = old; bracketKeys = false
    for s in syls {
        let full = s.text(old: old)
        for n in 1...full.count {
            let x = String(full.prefix(n)).precomposedStringWithCanonicalMapping
            rawTotal += 1
            let r = rawKeys(x)
            if !r.isEmpty && telex(r) == x { continue }
            let (plain, key) = stripTone(x)
            let y = telex(rawKeys(plain) + key)
            if !key.isEmpty, y != x, stripTone(y).0 == plain, stripTone(y).1 == key { unreachable += 1; continue }
            if rawBad < 15 { print("  [raw] \(old ? "old" : "new") \(x): rawKeys=\(r) telex=\(telex(r))") }
            rawBad += 1
        }
    }
}
print("== raw: \(rawTotal) texts, \(rawBad) fail, \(unreachable) skipped (engine cannot show that tone position)")
for x in ["as", "aw", "aa", "dd", "w", "windows", "boss", "ưindow", "gôgle", "tẽt", "Đắk", "thuơ", "Thuở", "KW"] {
    oldToneStyle = true
    if telex(rawKeys(x)) != x { rawBad += 1; print("  [raw] \(x): rawKeys=\(rawKeys(x))") }
}
bad += rawBad
print(bad == 0 ? "ok" : "\(bad) failed")
if bad > 0 { exit(1) }

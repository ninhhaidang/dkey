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
print(bad == 0 ? "ok" : "\(bad) failed")
if bad > 0 { exit(1) }

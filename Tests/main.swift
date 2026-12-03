// Run: swiftc -O Sources/Telex.swift Sources/Hotkey.swift Sources/Macro.swift Sources/AppRules.swift Tests/*.swift -o /tmp/dkey-tests && /tmp/dkey-tests
// Measures the engine against docs/telex-spec.md + EVKey parity (VNI, Simple Telex 1/2, Telex+VNI, options, Macro, AppRules).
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
    // a real Vietnamese word must never be put back to its keys at the end of the word (spec §6)
    oldToneStyle = old; bracketKeys = false
    let wrong = (cases + realWords).filter { shouldRestore($0.keys) }
    for c in wrong.prefix(10) { print("  [restore-vn] \(c.keys) (\(c.want))") }
    print("== restore-vn \(old ? "old" : "new"): \(wrong.isEmpty ? "ok" : "\(wrong.count) fail")")
    bad += wrong.count
}
bad += run("real words", realWords.map { var c = $0; c.old = true; return c }
    + stylePairs.flatMap { [Case(keys: $0.0, want: $0.1, label: "style-old", old: true), Case(keys: $0.0, want: $0.2, label: "style-new", old: false)] })
bad += run("english/revert", englishCases.map { Case(keys: $0, want: $1, label: "english") })
bad += run("legacy", legacyCases)

// Restore decision (spec §6): invalid at the end of the word AND the engine changed something.
var restoreBad = 0
for (k, want) in [("window", true), ("windows", true), ("google", true), ("text", true), ("first", false), ("test", false), ("boss", false),
                  ("bosss", false), ("wwindows", false), ("ask", false), ("vieetj", false), ("users", true), ("clear", false), ("tieengs", false), ("asks", true), ("Ddawsk", false),
                  // rime check: the base letters fit, the marked rime does not
                  ("we", true), ("use", true), ("music", true), ("book", true), ("look", true), ("data", true), ("keep", true), ("safari", true),
                  ("nginx", true), ("qas", true), ("Ddawk", false), ("Bucs", false), ("huow", false), ("ddaat", true),
                  // a revert inside an English word is not deliberate
                  ("express", true), ("message", true), ("office", true), ("error", true), ("ass", false), ("aff", false), ("xooong", false),
                  // ...but a mixed-case word is typed on purpose (InS = Ín, InSS = InS)
                  ("Message", true), ("MESSAGE", true), ("InSSAR", false), ("InSAR", true),
                  // đ alone and abbreviations starting with đ (lowercase, Title Case, ALL CAPS)
                  ("dd", false), ("Dd", false), ("DD", false), ("DDN", false), ("DDHQG", false), ("DDHY", false), ("ddn", false),
                  ("ddm", false), ("Ddm", false), ("DDM", false), ("ddc", false), ("Ddc", false), ("ddk", false),
                  ("ddt", false), ("ddh", false), ("ddcm", false), ("ddmm", false), ("ddhy", false),
                  ("ddawks", true), ("dddm", false), ("dddr", false),
                  // rare real rimes and oo loanwords stay; p final needs sắc/nặng at the end of the word
                  ("uwmf", false), ("huwnf", false), ("khuaang", false), ("tuyps", false), ("ngoaps", false), ("oawpj", false),
                  ("nhoepj", false), ("loengr", false), ("choecs", false), ("leeng", false), ("yeengr", false), ("soosoc", false),
                  ("goofong", false), ("corp", true), ("mapf", false),
                  // qu / gi / 3-char initial + w; reach-back đ revert vs English words; reach-back circumflex undo; non-adjacent w
                  ("quus", true), ("quuw", false), ("giis", false), ("nghw", false),
                  ("didd", false), ("dadd", false), ("daydd", false),
                  ("daddy", true), ("diddle", true), ("dodder", true), ("dudding", true),
                  ("nhanaa", false), ("cocoon", true), ("beechen", true), ("hoopoe", true), ("woom", true),
                  ("ownhood", true), ("townhood", true), ("hoopwood", true), ("longwool", true), ("cocowood", true), ("nonwoody", true),
                  ("downward", true), ("downwind", true), ("winwin", true)]
where shouldRestore(k) != want { restoreBad += 1; print("  [restore] \(k): got \(!want), want \(want)") }
bracketKeys = true
for k in ["cos[[", "ddaay[[", "muas]]", "tooi[["] where shouldRestore(k) { restoreBad += 1; print("  [restore] \(k) (brackets): got true, want false") }
// CapsLock with bracket keys: [ -> Ơ, ] -> Ư, Shift+[ -> ơ, double-tap reverts to literal [ / {
bracketCaps = true
for (k, want) in [("[", "Ơ"), ("]", "Ư"), ("{", "ơ"), ("}", "ư"), ("M]A", "MƯA"), ("T][NGF", "TƯỜNG"), ("[[", "["), ("]]", "]"), ("{{", "{"), ("}}", "}")]
where telex(k) != want { restoreBad += 1; print("  [brackets-caps] \(k): got \(telex(k)), want \(want)") }
if telex("LIST[") != "LITỚ" || !shouldRestore("LIST[") { restoreBad += 1; print("  [brackets-caps] LIST[: got \(telex("LIST[")) restore=\(shouldRestore("LIST["))") }
bracketCaps = false
bracketKeys = false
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
            // Backspace moves such a tone to where the engine puts it (hoá -> hóa), so tone keys keep working
            if !key.isEmpty, y != x, stripTone(y).0 == plain, stripTone(y).1 == key, let r = retone(x), telex(r) == y { unreachable += 1; continue }
            if rawBad < 15 { print("  [raw] \(old ? "old" : "new") \(x): rawKeys=\(r) telex=\(telex(r))") }
            rawBad += 1
        }
    }
}
print("== raw: \(rawTotal) texts, \(rawBad) fail, \(unreachable) re-toned (engine puts that tone elsewhere, Backspace moves it)")
oldToneStyle = true
for (x, more, want) in [("hoá", "f", "hòa"), ("khoả", "f", "khòa"), ("toá", "n", "toán")] {
    guard let r = retone(x), telex(r + more) == want else { rawBad += 1; print("  [retone] \(x) + \(more): \(retone(x).map { telex($0 + more) } ?? "nil"), want \(want)"); continue }
}
for x in ["as", "aw", "aa", "dd", "đm", "đc", "w", "did", "dad", "windows", "boss", "ưindow", "gôgle", "tẽt", "Đắk", "thuơ", "Thuở", "KW"] {
    oldToneStyle = true
    if telex(rawKeys(x)) != x { rawBad += 1; print("  [raw] \(x): rawKeys=\(rawKeys(x))") }
}
bad += rawBad

// Hotkey ⌃⇧: each step is the modifiers held after a flags change, or K for a normal key. Want = toggles fired.
let C: UInt64 = 1 << 18, S: UInt64 = 1 << 17, A: UInt64 = 1 << 19, K = UInt64.max
let hk: [(String, [UInt64], Int)] = [
    ("quick ⌃⇧", [C, C|S, C, 0], 1),
    ("both at once", [C|S, 0], 1),
    ("hold ⌃ tap ⇧ x3", [C, C|S, C, C|S, C, C|S, C, 0], 3),
    ("hold ⇧ tap ⌃ x2", [S, C|S, S, C|S, S, 0], 2),
    ("⌃⇧T then tap ⇧", [C, C|S, K, C, C|S, C, 0], 1),
    ("extra ⌥", [C, C|S, C|S|A, C|S, C, 0], 0),
    ("⌃ alone", [C, 0, C, 0], 0),
]
var hkBad = 0
for (name, steps, want) in hk {
    var t = ModTap(), n = 0
    for s in steps { if s == K { t.key() } else if t.flags(s, target: C|S) { n += 1 } }
    if n != want { hkBad += 1; print("  [hotkey] \(name): fired \(n), want \(want)") }
}
// app switched with ⌃⇧⌥ still held: forget() seeds prev with the held modifiers, so letting go of ⌥ then ⌃⇧ is no tap
var t1 = ModTap(prev: C|S|A); if [C|S, C, 0].contains(where: { t1.flags($0, target: C|S) }) { hkBad += 1; print("  [hotkey] fired after app switch") }
var t0 = ModTap(); if [C, C|S, C, 0].contains(where: { t0.flags($0, target: 0) }) { hkBad += 1; print("  [hotkey] key combo hotkey fired on modifiers") }
print("== hotkey: \(hkBad == 0 ? "ok" : "\(hkBad) fail")")
bad += hkBad

// === EVKey Parity: VNI full corpus + VNI rules + Simple Telex 1/2 + Telex+VNI + options ===
func toVniInPlace(_ s: Syl) -> String {
    let m: [Character: String] = ["â": "a6", "ê": "e6", "ô": "o6", "ă": "a8", "ơ": "o7", "ư": "u7", "đ": "d9"]
    let t: [Character: String] = ["s": "1", "f": "2", "r": "3", "x": "4", "j": "5"]
    return (s.head + s.nuc + s.fin).map { m[$0] ?? String($0) }.joined() + (s.tone.flatMap { t[$0] } ?? "")
}
var evkBad = 0
inputMethod = .vni; bracketKeys = false; freeMark = true; spellCheck = true; allowFjwz = false
var vniTotal = 0, vniFail = 0
for old in [true, false] {
    oldToneStyle = old
    for s in syls {
        vniTotal += 1
        let k = toVniInPlace(s), want = s.text(old: old), got = telex(k)
        if got != want {
            if vniFail < 10 { print("  [vni-corpus] \(k): got \(got), want \(want)") }
            vniFail += 1
        }
        if shouldRestore(k) {
            if vniFail < 10 { print("  [vni-restore] \(k) (\(want)) wrongly restored") }
            vniFail += 1
        }
    }
}
print("== vni-corpus: \(vniTotal - vniFail)/\(vniTotal) pass, \(vniFail) fail")
evkBad += vniFail

// VNI specific cases, revert, direct switching, rawKeys, and developer tokens
oldToneStyle = false
for (k, want) in [
    ("vie6t5", "việt"), ("viet65", "việt"), ("nguo7i2", "người"), ("d9uo7c5", "được"), ("thuo73", "thuở"), ("huo7", "huơ"),
    ("huo7ng", "hương"), ("huo7u", "hươu"), ("hoa2", "hoà"), ("thuy3", "thuỷ"), ("D9a81k", "Đắk"),
    ("a66", "a6"), ("o77", "o7"), ("a88", "a8"), ("d99", "d9"), ("a11", "a1"), ("a10", "a"), ("a0", "a0"),
    ("mo7n7", "mon7"), ("ma8t8", "mat8"),
    ("a86", "â"), ("a68", "ă"), ("o76", "ô"), ("o67", "ơ"), ("oi76", "ôi"), ("oi67", "ơi"),
    ("uo76", "uô"), ("uo67", "ươ"), ("muo7ng6", "muông"), ("muo6n17", "mướn"), ("nguo7i26", "nguồi"),
    ("sha256", "sha256"), ("md5", "md5"), ("utf8", "utf8"), ("base64", "base64"), ("es6", "es6"),
    ("ipv4", "ipv4"), ("mp3", "mp3"), ("h2o", "h2o"), ("ec2", "ec2"), ("v8", "v8"), ("123", "123"),
    ("use1", "use1"), ("book6", "book6"),
] where telex(k) != want { evkBad += 1; print("  [vni] \(k): got \(telex(k)), want \(want)") }
for (k, want) in [("ue1", true), ("ba6k", true), ("co3p", true), ("da6t", true), ("use1", false), ("book6", false), ("sha256", false), ("ec2", false), ("a66", false), ("o77", false)]
where shouldRestore(k) != want { evkBad += 1; print("  [vni-restore] \(k): got \(!want), want \(want)") }
for w in ["việt", "người", "được", "thuở", "huơ", "hương", "Đắk", "a1", "a6", "o7", "a8", "d9"] {
    let r = rawKeys(w)
    if telex(r) != w { evkBad += 1; print("  [vni-raw] \(w): rawKeys=\(r) telex=\(telex(r))") }
}
oldToneStyle = true
if let r = retone("hoá"), telex(r + "2") == "hòa" {} else { evkBad += 1; print("  [vni-retone] hoá + 2 failed") }

// Simple Telex 1 & 2, Telex + VNI
oldToneStyle = false; bracketKeys = true
inputMethod = .simpleTelex1
for (k, want) in [("w", "w"), ("tw", "tw"), ("window", "window"), ("[", "["), ("]", "]"), ("aw", "ă"), ("ow", "ơ"), ("uw", "ư"), ("dduwowcj", "được")]
where telex(k) != want { evkBad += 1; print("  [st1] \(k): got \(telex(k)), want \(want)") }
inputMethod = .simpleTelex2
for (k, want) in [("w", "w"), ("window", "window"), ("tw", "tư"), ("nhw", "như"), ("[", "["), ("]", "]"), ("dduwowcj", "được")]
where telex(k) != want { evkBad += 1; print("  [st2] \(k): got \(telex(k)), want \(want)") }
inputMethod = .telexVni
for (k, want) in [("vieet5", "việt"), ("d9uwowcj", "được"), ("nguo7if", "người"), ("t][ng2", "tường"), ("a86", "â")]
where telex(k) != want { evkBad += 1; print("  [telex+vni] \(k): got \(telex(k)), want \(want)") }

// Engine options: freeMark = false, spellCheck = false, allowFjwz = true
inputMethod = .telex; bracketKeys = false
freeMark = false
for (k, want) in [("nhana", "nhana"), ("nhaan", "nhân"), ("dayd", "dayd"), ("dday", "đay"), ("hoacwj", "hoacwj"), ("hoawcj", "hoặc"), ("toans", "toán"), ("tieengs", "tiếng")]
where telex(k) != want { evkBad += 1; print("  [no-freemark] \(k): got \(telex(k)), want \(want)") }
freeMark = true

spellCheck = false
for (k, want) in [("prof", "prò"), ("kroong", "krông"), ("fowr", "fở"), ("zaayj", "zậy"), ("mapf", "màp"), ("aaa", "aa")]
where telex(k) != want { evkBad += 1; print("  [no-spell] \(k): got \(telex(k)), want \(want)") }
if shouldRestore("google") || shouldRestore("window") { evkBad += 1; print("  [no-spell] shouldRestore must be false") }
spellCheck = true

allowFjwz = true
for (k, want) in [("fas", "fá"), ("jif", "jì"), ("zaayj", "zậy"), ("fowr", "fở"), ("wwas", "wá"), ("wwindows", "windows")]
where telex(k) != want { evkBad += 1; print("  [fjwz] \(k): got \(telex(k)), want \(want)") }
for k in ["fas", "jif", "zaayj", "fowr", "wwas"] where shouldRestore(k) { evkBad += 1; print("  [fjwz-restore] \(k) wrongly restored") }
allowFjwz = false
print("== evkey-modes: \(evkBad == 0 ? "ok" : "\(evkBad) fail")")
bad += evkBad

// === MacroStore tests ===
var macroBad = 0
let ms = MacroStore(loadSaved: false)
ms.upsert(trigger: "kh", replacement: "không", persist: false)
ms.upsert(trigger: "k", replacement: "không", persist: false)
ms.upsert(trigger: "vn", replacement: "Việt Nam", persist: false)
ms.upsert(trigger: "url", replacement: "https://example.com", persist: false)
for (typed, want) in [("kh", "không"), ("Kh", "Không"), ("KH", "KHÔNG"), ("k", "không"), ("K", "Không"), ("vn", "Việt Nam"), ("VN", "VIỆT NAM"), ("url", "https://example.com")] {
    if ms.expand(raw: typed, shown: typed) != want { macroBad += 1; print("  [macro] \(typed): got \(ms.expand(raw: typed, shown: typed) ?? "nil"), want \(want)") }
}
let evkFile = ";DO NOT DELETE THIS LINE*** version=1 ***\ny<<<version=1>>>\n# comment\n\nko:không\nurl:https://example.com:8080\n"
let parsed = MacroStore.parseText(evkFile)
if parsed.count != 2 || parsed[0].trigger != "ko" || parsed[0].replacement != "không" || parsed[1].replacement != "https://example.com:8080" {
    macroBad += 1; print("  [macro-parse] failed: \(parsed)")
}
let roundTrip = MacroStore.parseText(MacroStore.exportText(parsed))
if roundTrip.map(\.trigger) != parsed.map(\.trigger) || roundTrip.map(\.replacement) != parsed.map(\.replacement) {
    macroBad += 1; print("  [macro-export] round-trip mismatch")
}
print("== macro: \(macroBad == 0 ? "ok" : "\(macroBad) fail")")
bad += macroBad

// === AppRules tests ===
var appBad = 0
let rules = AppRules(loadSaved: false)
rules.smartSwitch = true
rules.excludeEnabled = true
rules.addExcluded("com.apple.Terminal", persist: false)
if !rules.isExcluded("com.apple.terminal") { appBad += 1; print("  [app-rules] terminal should be excluded") }
rules.recordToggle(bundleID: "com.apple.Terminal", enabled: true, persist: false)
if rules.stateForApp("com.apple.terminal") != nil { appBad += 1; print("  [app-rules] excluded app should not record state") }
rules.recordToggle(bundleID: "com.tinyspeck.slackmacgap", enabled: true, persist: false)
rules.recordToggle(bundleID: "com.microsoft.VSCode", enabled: false, persist: false)
if rules.stateForApp("com.tinyspeck.slackmacgap") != true || rules.stateForApp("com.microsoft.vscode") != false {
    appBad += 1; print("  [app-rules] smart switch state mismatch")
}
if autocompleteFix(for: "com.google.Chrome") != .nbsp
    || autocompleteFix(for: "com.google.Chrome", chromeShiftLeft: true) != .shiftLeft
    || autocompleteFix(for: "company.thebrowser.Browser") != .nbsp
    || autocompleteFix(for: "com.apple.Safari") != .zwnj
    || autocompleteFix(for: "org.mozilla.firefox") != .zwnj
    || autocompleteFix(for: "com.microsoft.Excel") != .quote
    || autocompleteFix(for: "com.apple.Terminal") != .none {
    appBad += 1; print("  [app-rules] autocompleteFix mismatch")
}
print("== app-rules: \(appBad == 0 ? "ok" : "\(appBad) fail")")
bad += appBad

print(bad == 0 ? "ok" : "\(bad) failed")
if bad > 0 { exit(1) }

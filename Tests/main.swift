// Run: swiftc Sources/Telex.swift Tests/main.swift -o /tmp/dkey-test && /tmp/dkey-test
import Foundation
let cases: [(String, String)] = [
    ("vieetj", "việt"), ("Vieetj", "Việt"), ("nguowif", "người"), ("dduwowcj", "được"),
    ("thuwowngf", "thường"), ("toans", "toán"), ("hoaf", "hoà"), ("chuyeenr", "chuyển"),
    ("quas", "quá"), ("gias", "giá"), ("giaos", "giáo"), ("DDaaj", "Đậ"), ("aw", "ă"), ("w", "ư"),
    ("kids", "kids"), ("first", "first"), ("clear", "clear"), ("class", "class"), ("clas", "clas"), ("muas", "múa"), ("tuoons", "tuốn"),
    ("Xin", "Xin"), ("ddaya", "đây"), ("dayad", "đây"), ("taua", "tâu"), ("tauas", "tấu"), ("meue", "mêu"), ("toio", "tôi"), ("nhana", "nhân"), ("hoaa", "hoâ"), ("daayd", "đây"), ("Dayd", "Đay"), ("dod", "đo"), ("nguyj", "nguỵ"), ("quys", "quý"), ("huyf", "huỳ"), ("huynhf", "huỳnh"), ("nhansa", "nhấn"), ("viete", "viêt"), ("ww", "w"), ("wwin", "win"), ("www", "ww"), ("oww", "ow"), ("chuaww", "chuaw"), ("thwowngf", "thường"), ("chuaw", "chưa"), ("muaws", "mứa"), ("nguoiw", "ngươi"), ("ruouw", "rươu"), ("hoawcj", "hoặc"), ("quaw", "quă"), ("thuocws", "thước"), ("oiw", "ơi"), ("uiw", "ưi"), ("chaof", "chào"), ("tieengs", "tiếng"), ("vieetj", "việt"),
]
var bad = 0
for (i, o) in cases where telex(i) != o { print("FAIL \(i): got \(telex(i)), want \(o)"); bad += 1 }
oldToneStyle = true
for (i, o) in [("nguyj", "ngụy"), ("huyf", "hùy"), ("hoaf", "hòa"), ("khoer", "khỏe"), ("huynhf", "huỳnh"), ("quys", "quý"), ("toans", "toán")]
where telex(i) != o { print("FAIL old-style \(i): got \(telex(i)), want \(o)"); bad += 1 }
bracketKeys = true
for (i, o) in [("[", "ơ"), ("]", "ư"), ("{", "Ơ"), ("nh[", "nhơ"), ("m]a", "mưa"), ("m]as", "mứa"), ("ng][if", "người"), ("t]ngf", "từng"), ("t][ngf", "tường"), ("mua]", "mưa"), ("mua]s", "mứa"), ("]]", "]"), ("mua]]", "mua]"), ("]]]", "]]"), ("m]", "mư"), ("ho[", "hơ"), ("[[", "["), ("tho[ng", "thơng")]
where telex(i) != o { print("FAIL brackets \(i): got \(telex(i)), want \(o)"); bad += 1 }
bracketKeys = false
if telex("[") != "[" { print("FAIL brackets off"); bad += 1 }
print(bad == 0 ? "ok" : "\(bad) failed")
if bad > 0 { exit(1) }

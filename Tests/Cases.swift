import Foundation

// Hand-written anchors. Format: "keys=word" tokens. Style-independent (no bare oa/oe/uy tone).
let realWordText = """
xin=xin chaof=chào camr=cảm own=ơn tooi=tôi laf=là mootj=một hai=hai ba=ba boons=bốn nawm=năm saus=sáu bayr=bảy tams=tám
chins=chín muwowif=mười trawm=trăm nghinf=nghìn nguwowif=người truwowngf=trường nghieeng=nghiêng khuya=khuya quyeenf=quyền
giuwowngf=giường Vieetj=Việt Nam=Nam Haf=Hà Nooij=Nội Ddaf=Đà Nawngx=Nẵng Huees=Huế Saif=Sài Gonf=Gòn Ddawsk=Đắk Lawsk=Lắk
Bawcs=Bắc Kajn=Kạn Kon=Kon Tum=Tum Ddieenj=Điện Bieen=Biên Phus=Phú Quoocs=Quốc Nguyeenx=Nguyễn Traanf=Trần Lee=Lê Phamj=Phạm
Hoangf=Hoàng Huynhf=Huỳnh Vux=Vũ Vox=Võ Ddawngj=Đặng Buif=Bùi Ddoox=Đỗ Ddoongf=Đồng Ddaf=Đà Lajt=Lạt
nguyeenx=nguyễn khuyur=khuỷu thuowr=thuở dduwowcj=được dduwocj=được dduowcj=được giuwax=giữa quoocs=quốc giwf=giừ
tieengs=tiếng tieesng=tiếng nhana=nhân dayad=đây daayd=đây hoasn=hoán asf=à quas=quá gias=giá giaf=già quys=quý cuar=của
muaf=mùa muas=múa gif=gì ginf=gìn giwx=giữ giowf=giờ giaos=giáo gieo=gieo giaanj=giận gioir=giỏi gieeng=giêng giuwaf=giừa
hoangf=hoàng toanf=toàn hoaif=hoài hoaij=hoại thuyeenf=thuyền chuyeenr=chuyển tuaanf=tuần xuaats=xuất thuees=thuế quee=quê
tachs=tách bichj=bịch hocj=học lacs=lác thuoocs=thuốc thuwocs=thước ruwowuj=rượu ruouwj=rượu cuoois=cuối buoonf=buồn mieengj=miệng
bieenr=biển nhieeuf=nhiều yeeus=yếu kieems=kiếm chieecs=chiếc dduwowngf=đường ddenf=đèn ddaauj=đậu xeeps=xếp teets=tết
keets=kết meef=mề banhs=bánh kinhs=kính ddichj=địch sachs=sách lichj=lịch thanhf=thành nhanh=nhanh xanh=xanh cam=cam anh=anh
ddanhs=đánh ngoaif=ngoài hoawcj=hoặc hoanf=hoàn ddowif=đời mowis=mới chowf=chờ nhows=nhớ cuwa=cưa thuwaf=thừa huwowngs=hướng
nuwowcs=nước hoongf=hồng thoongs=thống ddoong=đông trangs=tráng nawng=năng nawngj=nặng lawm=lăm cawn=căn mawts=mắt aan=ân
aans=ấn daaus=dấu daayf=dầy tay=tay ngayf=ngày nhaats=nhất nhaanj=nhận caaps=cấp ddaats=đất taats=tất ddooi=đôi ddoois=đối
toois=tối mooij=mội bongs=bóng ddoongj=động hongf=hòng cos=có cof=cò kem=kem kee=kê ghees=ghế ghe=ghe nghe=nghe nghes=nghé
ngoons=ngốn ys=ý kys=ký kyf=kỳ lys=lý tyr=tỷ quyf=quỳ buyts=buýt tuyeetj=tuyệt nguyeen=nguyên quyeets=quyết khuyeets=khuyết
yeen=yên yeeu=yêu huow=huơ huwow=hươ huowr=huở huowng=hương huowu=hươu huwowngj=hượng tuowi=tươi tuwowi=tươi tuoiwj=tượi cuwowif=cười ddi=đi ddeens=đến veef=về awn=ăn
uoongs=uống ngur=ngủ lamf=làm chowi=chơi nois=nói nhinf=nhìn thaays=thấy bieets=biết hieeur=hiểu thuwowng=thương muoons=muốn
khoong=không thuown=thươn thuow=thuơ Thuow=Thuơ Huow=Huơ quow=quơ muaw=mưa ruouw=rươu quaw=quă tw=tư nhw=như w=ư kw=kw
"""

let realWords: [Case] = realWordText.split(whereSeparator: { $0 == " " || $0 == "\n" }).map {
    let p = $0.split(separator: "=", maxSplits: 1)
    return Case(keys: String(p[0]), want: String(p[1]).precomposedStringWithCanonicalMapping, label: "word")
}

// Tone-style dependent words: (keys, old style, new style).
let stylePairs: [(String, String, String)] = [
    ("hoaf", "hòa", "hoà"), ("hoes", "hóe", "hoé"), ("khoer", "khỏe", "khoẻ"), ("thuyr", "thủy", "thuỷ"), ("nguyj", "ngụy", "nguỵ"),
    ("huyf", "hùy", "huỳ"), ("hoas", "hóa", "hoá"), ("Hoaf", "Hòa", "Hoà"), ("HOAF", "HÒA", "HOÀ"), ("xoes", "xóe", "xoé"),
]

// English / non-Vietnamese and the revert/freeze rules (live telex() output, spec §2, §3, §5, §6).
let englishCases: [(String, String)] = [
    ("clear", "clear"), ("first", "first"), ("kids", "kids"), ("class", "class"), ("clas", "clas"),
    ("test", "tét"), ("boss", "bos"), ("bosss", "boss"), ("ask", "ák"), ("assk", "ask"), ("asks", "áks"), ("Ddawks", "Đăks"), ("Lawsk", "Lắk"), ("users", "úe"),
    ("chatf", "chatf"), ("hocx", "hocx"), ("bichr", "bichr"), ("google", "gôgle"), ("tachs", "tách"),
    ("mapf", "mapf"), ("april", "april"), ("reproduce", "reproduce"), ("deprive", "deprive"), ("capricorn", "capricorn"),
    // direct diacritic switching (ă <-> â, ơ <-> ô, ơi <-> ôi, ươ <-> uô) like EVKey
    ("nhawa", "nhâ"), ("nhawna", "nhân"), ("nhawnsa", "nhấn"), ("nhawaw", "nhă"), ("nhawaa", "nhaa"),
    ("towo", "tô"), ("towio", "tôi"), ("towiso", "tối"), ("towow", "tơ"), ("towoo", "too"),
    ("dduwowo", "đuô"), ("muwowngo", "muông"), ("muwowngow", "mương"), ("nguowifo", "nguồi"), ("dduwowcjo", "đuộc"),
    ("quawa", "quâ"), ("quowo", "quô"), ("hoawa", "hoăa"), ("thuowo", "thuô"), ("huowo", "huô"), ("woom", "ưoom"),
    ("aaa", "aa"), ("eee", "ee"), ("ooo", "oo"), ("ddd", "dd"), ("aww", "aw"), ("oww", "ow"), ("uww", "uw"), ("ww", "w"),
    ("ass", "as"), ("aff", "af"), ("ajj", "aj"), ("asss", "ass"), ("aaaa", "aaa"), ("dddd", "ddd"), ("xooong", "xoong"),
    ("az", "az"), ("asz", "a"), ("asf", "à"), ("kw", "kw"), ("ew", "ew"), ("yw", "yw"), ("aiw", "aiw"), ("aiwa", "aiwa"),
    // â/ê/ô only where the cluster allows it; a frozen word keeps its tone where it was
    ("taojo", "tạoo"), ("keoo", "keoo"), ("oroooo", "ỏooo"), ("orooo", "ỏoo"), ("taojoo", "tạooo"),
    // â/ê/ô never follow ư; Ww keeps the capital
    ("wfaa", "ừaa"), ("uwaa", "ưaa"), ("Wwindows", "Windows"), ("Ww", "W"), ("gisww", "gíw"),
    // qu / gi / 3-char initial + w; full ươ revert; reach-back đ revert
    ("nghw", "nghw"), ("ghw", "ghw"), ("qw", "qw"), ("quw", "quw"), ("quuw", "quuw"), ("ngiw", "ngiw"), ("giis", "giis"),
    ("dduwoww", "đuow"), ("thuwoww", "thuow"), ("uwoww", "uow"),
    ("didd", "did"), ("dadd", "dad"), ("dodd", "dod"), ("daydd", "dayd"),
]

// Cases kept from the earlier hand-written Tests/main.swift. `old` = tone style, `br` = bracketKeys.
let legacyCases: [Case] = {
    let general: [(String, String)] = [
        ("vieetj", "việt"), ("Vieetj", "Việt"), ("nguowif", "người"), ("dduwowcj", "được"), ("thuwowngf", "thường"), ("toans", "toán"),
        ("hoaf", "hoà"), ("chuyeenr", "chuyển"), ("quas", "quá"), ("gias", "giá"), ("giaos", "giáo"), ("DDaaj", "Đậ"), ("aw", "ă"),
        ("w", "ư"), ("kids", "kids"), ("first", "first"), ("clear", "clear"), ("class", "class"), ("clas", "clas"), ("muas", "múa"),
        ("tuoons", "tuốn"), ("Xin", "Xin"), ("ddaya", "đây"), ("dayad", "đây"), ("taua", "tâu"), ("tauas", "tấu"), ("meue", "mêu"),
        ("toio", "tôi"), ("nhana", "nhân"), ("hoaa", "hoaa"), ("daayd", "đây"), ("Dayd", "Đay"), ("dod", "đo"), ("nguyj", "nguỵ"),
        ("quys", "quý"), ("huyf", "huỳ"), ("huynhf", "huỳnh"), ("nhansa", "nhấn"), ("viete", "viêt"), ("ww", "w"), ("wwin", "win"),
        ("www", "ww"), ("oww", "ow"), ("chuaww", "chuaw"), ("thwowngf", "thường"), ("chuaw", "chưa"), ("muaws", "mứa"),
        ("nguoiw", "ngươi"), ("ruouw", "rươu"), ("hoawcj", "hoặc"), ("quaw", "quă"), ("thuocws", "thước"), ("oiw", "ơi"),
        ("uiw", "ưi"), ("chaof", "chào"), ("tieengs", "tiếng"),
    ]
    let oldStyle: [(String, String)] = [("nguyj", "ngụy"), ("huyf", "hùy"), ("hoaf", "hòa"), ("khoer", "khỏe"), ("huynhf", "huỳnh"),
                                        ("quys", "quý"), ("toans", "toán")]
    let brackets: [(String, String)] = [
        ("[", "ơ"), ("]", "ư"), ("{", "Ơ"), ("nh[", "nhơ"), ("m]a", "mưa"), ("m]as", "mứa"), ("ng][if", "người"), ("t]ngf", "từng"),
        ("t][ngf", "tường"), ("mua]", "mưa"), ("mua]s", "mứa"), ("]]", "]"), ("mua]]", "mua]"), ("]]]", "]]"), ("m]", "mư"),
        ("ho[", "hơ"), ("[[", "["), ("tho[ng", "thơng"),
        ("ass[", "as["), ("{[", "{"), ("}]", "}"), ("[[a", "[a"), ("bajn[[", "bạn["), ("toois[[", "tối["), ("as{{", "á{"),
    ]
    return general.map { Case(keys: $0, want: $1, label: "general", old: false) }
        + oldStyle.map { Case(keys: $0, want: $1, label: "old-style", old: true) }
        + brackets.map { Case(keys: $0, want: $1, label: "brackets", old: true, br: true) }
        + [Case(keys: "[", want: "[", label: "brackets-off", old: true)]
}()

# Đặc tả gõ Telex của dKey

Chuẩn: hành vi Telex mặc định của **OpenKey** (tuyenvm/OpenKey, `Engine.cpp`, `Vietnamese.cpp`), trừ các ngoại lệ ghi rõ ở đây.
OpenKey là GPL: chỉ đọc để biết hành vi, không chép code.

Bộ test (`Tests/`) là đặc tả chạy được. Mọi thay đổi phải pass 100%.

Ngoài phạm vi: VNI/Simple Telex, từ điển tiếng Anh, nhớ ngôn ngữ theo app, gõ tắt (macro), phụ âm đầu `kr`.

## 1. Biến đổi cơ bản

- `aa → â`, `ee → ê`, `oo → ô`, `dd → đ`.
- `aw → ă`, `ow → ơ`, `uw → ư`.
- Dấu thanh: `s` sắc, `f` huyền, `r` hỏi, `x` ngã, `j` nặng, `z` xoá dấu.
- **Bỏ dấu tự do:** dấu thanh và dấu mũ/móc có thể gõ sau phụ âm cuối.
  - `tieengs`, `tieesng` → tiếng
  - `nhana` → nhân
  - `dayad`, `daayd` → đây
- **Dấu thanh tự dời** khi gõ thêm chữ: `hoasn → hoán`.
- **Đổi dấu:** gõ phím dấu khác thì thay dấu cũ: `asf → à`.

## 2. Gõ lặp để hoàn lại, và khoá từ

- **Gõ lặp:** gõ phím biến đổi lần thứ hai thì hoàn lại về chữ thường, kể cả khi dấu thanh đã dời chỗ (`hoasns → hoans`).
  Không đổi điều này: giữ dấu khi đã dời thì `roses` (kiểu mới), `boasts` thành `roé`, `boát`.
  - `aaa → aa`, `eee → ee`, `ooo → oo`, `ddd → dd`, `didd → did`, `daydd → dayd`
  - `aww → aw`, `oww → ow`, `uww → uw`, `ww → w`, `dduwoww → đuow`
  - `ass → as`, `aff → af`, `ajj → aj`
- **Khoá từ:** sau khi hoàn lại, mọi phím tiếp theo trong từ là chữ thường.
  - `asss → ass`, `aaaa → aaa`, `dddd → ddd` (không theo lỗi `dđ` của OpenKey)
  - `xooong → xoong`
- **Hết khoá** khi từ kết thúc, hoặc khi Backspace xoá đến trước chỗ hoàn lại.
- **Gõ `z`:** không có dấu thì `z` là chữ thường (`az → az`). Có dấu thì `z` xoá dấu: `asz → a`.

## 3. Phím `w`

- **`w` đứng một mình → ư**:
  - ở đầu từ: `w → ư`
  - sau một phụ âm: `tw → tư`
  - sau tr, th, ch, nh, ng, kh, gi, ph: `giwf → giừ`, `nhw → như`
- **`w` là chữ thường** khi đứng sau w, e, y, f, j, k, z, q, gh, ngh, qu: `kw → kw`, `nghw → nghw`, `quw → quw`.
- **Một nguyên âm:** a → ă, o → ơ, u → ư.
- **Hai nguyên âm:**
  - `uo → ươ`: `huow → hươ`, `tuowi → tươi`.
  - Sau `th` chỉ móc o, để gõ thuở: `thuow → thuơ`, `thuowr → thuở`. Áp dụng cho cả chữ hoa: `Thuow → Thuơ`. OpenKey sai chỗ này, ra `Thươ`.
  - Sau `q` chỉ móc o: `quow → quơ`.
  - `ua, ui, uu, oi` thì móc nguyên âm đầu: `muaw → mưa`, `ruouw → rươu`.
  - `oa` thì móc nguyên âm sau: `hoawcj → hoặc`. `qua` cũng vậy: `quaw → quă`.
  - Cặp khác: `w` là chữ thường và khoá từ.
- **Tự thành ươ:** gõ n, c, i, m, p, t, u sau `ưo`/`uơ` thì móc cả hai (`u` cho `rươu`, `hươu`; OpenKey không có `u`).
  - `dduwocj`, `dduowcj` → được
  - `thuown → thươn`

## 4. Đặt dấu thanh

- **Mặc định kiểu cũ:** `hòa, hòe, thủy, ngụy`. Tuỳ chọn kiểu mới: `hoà, hoè, thuỷ, nguỵ`. Lệch so với OpenKey: không có.
- **Có phụ âm cuối** thì dấu ở nguyên âm thứ hai: `hoàng, toàn`.
- **ê, ơ, ư, â, ă, ô** luôn nhận dấu: `tiếng, được, thuở, thuyền, nguyễn`.
- **Ba nguyên âm:** dấu ở nguyên âm giữa: `hoài, khuỷu, hoại`.
- **ia/ua** (không có gi/qu): dấu ở nguyên âm đầu: `mùa, múa, của`.
- **Có gi/qu:** dấu ở nguyên âm sau: `giá, già, quá, quý, giữa`.

## 5. Chính tả

**Phụ âm đầu:** (rỗng), b, c, ch, d, đ, g, gh, gi, h, k, kh, l, m, n, ng, ngh, nh, p, ph, q, qu, r, s, t, th, tr, v, x.
- Không bắt buộc c/k, g/gh, ng/ngh theo nguyên âm, để gõ được `Bắc Kạn`, `Kon Tum`.

**Phụ âm cuối:** (rỗng), c, ch, **k**, m, n, ng, nh, p, t.
- `k` cuối là ngoại lệ so với OpenKey, để gõ `ddawsk → đắk`, `Lawsk → Lắk`.
- Dấu phải gõ **trước** `k`: sau `k` cuối không phím dấu nào có tác dụng (`ddawks → đăks`, được khôi phục khi kết thúc từ).
  Không nới luật này: cho dấu sau `k` thì `oaks`, `soaks` thành `oák`, `soák`.
- Hệ quả: `ask → ák`. Muốn ra `ask` thì gõ `assk`. `asks` được khôi phục thành `asks`.

**Dấu thanh với c, ch, k, t cuối:** chỉ nhận sắc hoặc nặng.
- `tachs → tách`
- `chatf`, `hocx`, `bichr` giữ nguyên là chữ thường.
- p cuối không bị giới hạn: `mapf → màp`, giống OpenKey.

**Nhóm nguyên âm:** tối đa 3 chữ, thuộc danh sách hợp lệ (xem `clusters` trong `Telex.swift`).

**Khoá từ khi sai chính tả:**
- Khi từ đang gõ không thể thành âm tiết hợp lệ (phụ âm đầu sai, hoặc phần sau nguyên âm không thể thành phụ âm cuối), mọi phím tiếp theo là chữ thường.
- Những biến đổi đã có trên màn hình thì giữ nguyên, ví dụ `google` hiện là `gôgle`. Đến cuối từ thì khôi phục (mục 6).
- Từ hợp lệ thì vẫn gõ được: `clear`, `first`, `kids` giữ nguyên chữ thường.

## 6. Tự khôi phục từ sai (bật mặc định, có ô tắt)

- **Phím kết thúc từ:** cách, Enter, Tab, Esc, mũi tên, và mọi ký tự in được không phải chữ cái (dấu câu, chữ số, `_ @ + < >`…).
  - `window_size`, `google@gmail.com`, `window1` đều được khôi phục.
  - `[ ] { }` cũng kết thúc từ, trừ khi bật tuỳ chọn `[ → ơ`.
- **Điều kiện khôi phục:** từ **không** hợp lệ ở cuối từ và có ít nhất một biến đổi.
  - Khi đó thay chữ trên màn hình bằng đúng các phím đã gõ, rồi mới gửi phím kết thúc.
  - `windows → windows`, `google → google`, `text → text`, `first → first`.
- **Âm tiết hợp lệ ở cuối từ** xét cả vần có dấu (danh sách `rimes` trong `Telex.swift`), không chỉ chữ cái gốc:
  - `we → ưe`, `use → úe`, `music → muíc`, `book → bôk` không phải vần tiếng Việt, nên được khôi phục.
  - Phụ âm cuối c, ch, p, t phải có dấu sắc hoặc nặng: `data → dât`, `corp → cỏp`, `mapf → màp` được khôi phục.
  - `k` cuối chỉ đi với vần nhận được `c` và không có dấu mũ: `Đắk`, `Đăk`, `Búk` hợp lệ; `bôk` thì không.
  - `ng` không đứng trước i/y/e/ê, `gh`/`ngh` chỉ đứng trước i/e/ê: `nginx → ngĩn` được khôi phục.
  - `q` thiếu `u` không hợp lệ: `qas → qá` được khôi phục.
- **Không khôi phục** từ vẫn là âm tiết hợp lệ. Chấp nhận các trường hợp:
  - `test → tét`, `post → pót`
  - `boss → bos`: lần `s` thứ hai là hoàn lại; muốn ra `boss` thì gõ `bosss`.
- **Hoàn lại cố ý** (`ass`, `boss`, `wwindows`, `xooong`) không bị khôi phục, trừ khi đó là từ tiếng Anh:
  - chữ còn dấu tiếng Việt: `express → êps` được khôi phục thành `express`;
  - sau dấu vừa huỷ (dấu thanh hoặc `đ` ghép từ cuối từ) còn nguyên âm: `message → mesage`, `office → ofice`, `daddy`, `diddle`, `dodder` được khôi phục đầy đủ.
- **`đ` đứng riêng và viết tắt bắt đầu bằng `đ`** (mọi kiểu hoa/thường khi sau `đ` là phụ âm, hoặc toàn chữ hoa) không bị khôi phục: `dd → đ`, `ddm → đm`, `ddc → đc`, `Ddc → Đc`, `ddn → đn`, `DDN → ĐN`, `DDHQG → ĐHQG`, `DDHY → ĐHY` (vẫn khôi phục từ gõ sai sau `đ` + nguyên âm như `ddaat → ddaat`; gõ `dddm → ddm` nếu muốn giữ `dd`).
- Hoàn lại bằng `[[`/`]]` (khi bật `[ → ơ`) luôn là cố ý: `cos[[ → có[`.
- **Bấm chuột:** chỉ kết thúc từ, không gửi gì.

## 7. Backspace

- **Trong từ đang gõ:** xoá chữ cuối trên màn hình, rồi dựng lại chuỗi phím từ phần chữ còn lại, nên gõ dấu tiếp vẫn có tác dụng.
  - `vieet ⌫ j → việ`
  - `vieet ⌫ tj → việt`
  - `hoas ⌫ n → hón`
- **Điều kiện bất biến:** với mọi chữ x mà bộ gõ có thể hiện ra, `telex(raw(x)) == x`.
- **Dấu ở vị trí bộ gõ không đặt** (kiểu cũ: `hoán ⌫` còn `hoá`, bộ gõ chỉ hiện `hóa`): dời dấu về chỗ bộ gõ đặt rồi gõ tiếp bình thường: `hoán ⌫ f → hòa`.
- **Backspace mở khoá** từ đang bị khoá (mục 2 và 5) nếu phần còn lại hợp lệ.
- **Xoá qua dấu cách hoặc dấu câu** thì mở lại từ trước: `toan ␣ ⌫ s → toán`, `toan. ⌫ s → toán`.
  - Có nhiều ký tự kết thúc thì xoá hết chúng: `toan, ␣ ⌫⌫ s → toán`.
  - Từ đã được khôi phục cũng mở lại được, với các phím đã gõ: `vieet ␣ ⌫ j → việt`.
  - Chỉ nhớ một từ gần nhất. Enter, Tab, Esc, mũi tên, bấm chuột hay phím tắt ⌘/⌃/⌥ thì không mở lại được nữa.
- Không làm: phím dấu ngay sau dấu câu không với về từ trước (`toan.s` giữ nguyên), không sửa từ ở chỗ vừa bấm chuột.

## 8. Gửi phím vào ứng dụng

- **Cách gửi:** chỉ xoá phần khác ở cuối từ bằng N lần Backspace (keycode 51), rồi gửi phần đuôi Unicode NFC mới, mỗi sự kiện tối đa 20 ký tự UTF-16 (giới hạn của CGEvent).
- **Mẹo chống gợi ý tự điền** (bật mặc định, có ô tắt):
  - Trước khi xoá lùi, gõ U+202F rồi xoá thêm một lần, để mất gợi ý đang được chọn trong thanh địa chỉ Chrome/Safari, Excel…
  - Không áp dụng khi chỉ cần thêm chữ, không cần xoá lùi.
- **Kiểm tra tay** trong Chrome (thanh địa chỉ và ô nhập), Safari, VS Code, Terminal/iTerm, Messages/Zalo, Notes theo `docs/manual-test.md`.

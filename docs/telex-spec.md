# Đặc tả bộ gõ tiếng Việt của dKey

Chuẩn: tương thích trải nghiệm gõ **EVKey** (hỗ trợ đầy đủ Telex, VNI, Simple Telex 1, Simple Telex 2, Telex + VNI) trên nền Swift native Apple Silicon.

Bộ test (`Tests/`) là đặc tả chạy được. Mọi thay đổi phải pass 100%.

Ngoài phạm vi: từ điển tiếng Anh cỡ lớn, công cụ chuyển bảng mã TCVN3/VNI-Windows (dKey tập trung vào Unicode dựng sẵn NFC).

## 0. Kiểu gõ và tuỳ chọn (tương thích EVKey)

- **Kiểu gõ:**
  - **Telex (mặc định):** `aa/ee/oo/dd/aw/ow/uw/s/f/r/x/j/z`, `w → ư`, tuỳ chọn `[ → ơ`, `] → ư` (bật mặc định).
  - **VNI:** `1` sắc, `2` huyền, `3` hỏi, `4` ngã, `5` nặng, `0` xoá dấu, `6` mũ (`â/ê/ô`), `7` móc (`ơ/ư`), `8` trăng (`ă`), `9` `đ`. Chữ số `0-9` chỉ làm phím dấu khi đang có chữ phía trước (`123`, `2026` vẫn gõ bình thường).
  - **Simple Telex 1:** như Telex nhưng tắt `[`/`]` và không đổi `w` đứng lẻ thành `ư`.
  - **Simple Telex 2:** như Telex nhưng tắt `[`/`]` và không đổi `w` ở đầu từ thành `ư` (vẫn hỗ trợ `tw → tư`).
  - **Telex + VNI:** kích hoạt đồng thời cả phím Telex và phím số VNI.
- **Đặt dấu kiểu mới (mặc định như EVKey):** `hoà, hoè, thuỷ, nguỵ`. Bật tuỳ chọn **Đặt dấu kiểu cũ** để đổi sang `hòa, hòe, thủy, ngụy`.
- **Đặt dấu tự do (bật mặc định):** tắt đi thì dấu mũ (`â/ê/ô`), móc/trăng (`ă/ơ/ư`) và `đ` chỉ áp dụng khi gõ liền kề nguyên âm/`d` (không với qua phụ âm cuối: `nhana → nhana`, `dayd → dayd`, `hoacwj → hoacwj`; dấu thanh cuối từ như `toans → toán` vẫn hoạt động như EVKey).
- **Kiểm tra chính tả (bật mặc định):** tắt đi thì cho phép bỏ dấu tự do trên mọi chuỗi (`prò`, `krông`, `fở`, `zậy`, `màp`) và không tự khôi phục từ tiếng Anh.
- **Cho phép `f, j, w, z` làm phụ âm đầu (tắt mặc định):** khi bật, `fas → fá`, `jif → jì`, `zaayj → zậy`, `wwas → wá`.
- **Phím phục hồi từ thủ công (mặc định `Esc`, đổi/tắt được):** hoàn nhanh từ vừa bị đổi sai (`test → tét → test`, kể cả ngay sau dấu cách); khi dùng `Esc` mà từ không bị biến đổi thì `Esc` vẫn đi qua bình thường (không cản Vim/Spotlight/hộp thoại).
- **Tự viết hoa đầu câu (tắt mặc định):** viết hoa chữ cái đầu sau `Enter` và sau `. ! ?` kèm dấu cách.
- **Gõ tắt (Macro):** bảng viết tắt `trigger → replacement` tự khớp hoa/thường thông minh (`kh → không`, `Kh → Không`, `KH → KHÔNG`), có tuỳ chọn chạy cả khi tắt tiếng Việt và hỗ trợ nhập/xuất file `evkmacro.txt` của EVKey.
- **Nhớ ngôn ngữ theo ứng dụng & loại trừ ứng dụng:** tự nhớ trạng thái Việt/Anh theo từng `bundleIdentifier` (Smart Switch) và hỗ trợ danh sách loại trừ tự tắt tiếng Việt.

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
- **Đổi mũ/móc trực tiếp** (như EVKey/UniKey, không cần Backspace):
  - `ă ↔ â`, `ơ ↔ ô`, `ơi ↔ ôi`, `ươ ↔ uô`: `nhawa → nhâ`, `nhawna → nhân`, `towo → tô`, `towio → tôi`, `muwowngo → muông`, `nguowifo → nguồi`, và chiều ngược lại bằng `w` (`nhaaw → nhă`, `toow → tơ`, `muoonsw → mướn`).
  - Lưu ý: `hoawa → hoăa` (không có vần `hoâ`), `w` sinh `ư` không đổi thành `uô` (`woom` vẫn khôi phục). Hệ quả giống EVKey: `away → ây`.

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
  - `uo → ươ`: `tuowi → tươi`, `huwow → hươ`.
  - Sau `th` và `h` chỉ móc `o`, để gõ `thuở` và `huơ` (như EVKey): `thuow → thuơ`, `thuowr → thuở`, `huow → huơ`, `huowr → huở`. Áp dụng cho cả chữ hoa: `Thuow → Thuơ`, `Huow → Huơ`. Gõ thêm phụ âm cuối (`huowng → hương`, `huowu → hươu`) tự thành `ươ`.
  - Sau `q` chỉ móc o: `quow → quơ`.
  - `ua, ui, uu, oi` thì móc nguyên âm đầu: `muaw → mưa`, `ruouw → rươu`.
  - `oa` thì móc nguyên âm sau: `hoawcj → hoặc`. `qua` cũng vậy: `quaw → quă`.
  - Cặp khác: `w` là chữ thường và khoá từ.
- **Tự thành ươ:** gõ n, c, i, m, p, t, u sau `ưo`/`uơ` thì móc cả hai (`u` cho `rươu`, `hươu`; OpenKey không có `u`).
  - `dduwocj`, `dduowcj` → được
  - `thuown → thươn`

## 4. Đặt dấu thanh

- **Mặc định kiểu mới (như EVKey):** `hoà, hoè, thuỷ, nguỵ`. Tuỳ chọn kiểu cũ: `hòa, hòe, thủy, ngụy`.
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

**Dấu thanh với c, ch, k, p, t cuối:** chỉ nhận sắc hoặc nặng (như EVKey, tránh nhấp nháy ở các từ tiếng Anh như `april`, `reproduce`, `deprive`).
- `tachs → tách`
- `chatf`, `hocx`, `bichr`, `mapf` giữ nguyên là chữ thường.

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
- **Hoàn lại cố ý** (`ass`, `boss`, `wwindows`, `xooong`, `nhanaa`) không bị khôi phục, trừ khi đó là từ tiếng Anh:
  - chữ còn dấu tiếng Việt: `express → êps` được khôi phục thành `express`;
  - sau dấu vừa huỷ (dấu thanh hoặc `đ` ghép từ cuối từ) còn nguyên âm: `message → mesage`, `office → ofice`, `daddy`, `diddle`, `dodder` được khôi phục đầy đủ;
  - huỷ dấu mũ với qua phụ âm rồi gõ tiếp ký tự khác: `cocoon`, `beechen`, `hoopoe`, `ownhood`, `townhood` được khôi phục đầy đủ.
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
- **Xoá qua dấu cách hoặc dấu câu** thì mở lại các từ trước (tối đa 16 từ gần nhất): `toan ␣ ⌫ s → toán`, `toan. ⌫ s → toán`, `chao ban ⌫⌫⌫⌫ f → chào`.
  - Có nhiều ký tự kết thúc thì xoá hết chúng: `toan, ␣ ⌫⌫ s → toán`.
  - Từ đã được khôi phục cũng mở lại được, với các phím đã gõ: `vieet ␣ ⌫ j → việt`.
  - Enter, Tab, Esc, mũi tên, bấm chuột, giữ phím lặp (autorepeat) hay phím tắt ⌘/⌃/⌥ thì xoá lịch sử và không mở lại được nữa.
- Không làm: phím dấu ngay sau dấu câu không với về từ trước (`toan.s` giữ nguyên), không sửa từ ở chỗ vừa bấm chuột.

## 8. Gửi phím vào ứng dụng

- **Cách gửi:** chỉ xoá phần khác ở cuối từ bằng N lần Backspace (keycode 51), rồi gửi phần đuôi Unicode NFC mới, mỗi sự kiện tối đa 20 ký tự UTF-16 (giới hạn của CGEvent).
- **Giữ phím lặp (autorepeat):** sự kiện lặp phím không đi qua bộ gõ, đặt lại từ hiện tại để tránh biến đổi sai khi nhấn giữ phím.
- **CapsLock với `[`/`]`:** khi bật tuỳ chọn `[ → ơ` và CapsLock đang bật, `[`/`]` cho ra `Ơ`/`Ư` (và Shift+`[` cho ra `ơ`), gõ đúp `[[`/`]]` vẫn hoàn lại đúng `[`/`]`.
- **Sửa lỗi gợi ý tự điền theo từng ứng dụng** (bật mặc định, có ô tắt, học từ EVKey):
  - **Spotlight:** phát hiện qua cửa sổ đang hiển thị (`CGWindowListCopyWindowInfo`), ưu tiên thay trực tiếp qua Accessibility (`AXValue` + `AXSelectedTextRange`) với vòng chờ ngắn; nếu không được thì lùi bằng `Shift+Left` rồi gõ chữ mới.
  - **Trình duyệt Chromium** (Chrome, Edge, Brave, Arc, Dia, Vivaldi, Opera GX, Yandex): gửi `U+202F` rồi xoá thêm một lần.
  - **Safari, Firefox, Zen, Orion, Opera, JetBrains Rider:** gửi `U+200C` (ZWNJ) rồi xoá thêm một lần.
  - **Microsoft Excel:** gửi `'` (keycode 39) rồi xoá thêm một lần.
  - **Ứng dụng khác** (Terminal, VS Code, Notes, Slack, Zalo…): không chèn ký tự phụ, chỉ gửi Backspace + Unicode sạch.
  - Không áp dụng khi chỉ cần thêm chữ, không cần xoá lùi.
- **Kiểm tra tay** trong Chrome (thanh địa chỉ và ô nhập), Safari, Spotlight, Excel, VS Code, Terminal/iTerm, Messages/Zalo, Notes theo `docs/manual-test.md`.

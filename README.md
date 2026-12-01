<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme-banner-dark.png">
  <img src="docs/images/readme-banner-light.png" width="100%" alt="dKey: gõ Vieejt thành Việt, dấu mũ và dấu nặng tô đỏ">
</picture>

**Bộ gõ tiếng Việt Telex và VNI cho macOS. Miễn phí, mã nguồn mở, không thu thập dữ liệu.**

[![Phiên bản](https://img.shields.io/github/v/release/ninhhaidang/dkey?label=phi%C3%AAn%20b%E1%BA%A3n&color=121316)](https://github.com/ninhhaidang/dkey/releases/latest)
![macOS 14+ · Apple Silicon](https://img.shields.io/badge/macOS%2014%2B-Apple%20Silicon-121316)
[![Giấy phép MIT](https://img.shields.io/badge/gi%E1%BA%A5y%20ph%C3%A9p-MIT-121316)](LICENSE)

[**Tải dKey**](https://github.com/ninhhaidang/dkey/releases/latest) · [Bảng gõ](#bạn-gõ-dkey-viết) · [Cài đặt](#cài-đặt) · [Hỏi đáp](#câu-hỏi-thường-gặp) · [Trang chủ](https://dkey.ninhhaidang.com)

</div>

## Gõ thử ngay trong cài đặt

<p align="center"><img src="docs/images/settings-typing-light.png" width="720" alt="Trang Gõ phím trong cài đặt dKey: ô Gõ thử, phím chuyển Việt/Anh và vị trí dấu thanh"></p>

*Gõ Telex ở ô trên cùng là thấy kết quả ngay. Mọi thay đổi có hiệu lực tức thì.*

## Vì sao chọn dKey

- **Gõ đúng:** bộ gõ được kiểm thử với hơn 293 nghìn trường hợp Telex và VNI, sinh từ hơn 14 nghìn âm tiết tiếng Việt.
- **Nhẹ:** file cài đặt 2,6 MB, app khoảng 5 MB. Viết bằng Swift, chỉ dùng một thư viện ngoài là [Sparkle](https://sparkle-project.org) để tự cập nhật.
- **Riêng tư:** không thu thập dữ liệu. Mọi phím bạn gõ chỉ được xử lý trên máy. Mỗi ngày dKey hỏi GitHub một lần xem có bản mới, và bạn tắt được.
- **Quen tay:** phím chuyển, kiểu gõ, dấu kiểu mới và bảng gõ tắt giống EVKey, chuyển sang là gõ được ngay.
- **Hợp với macOS:** giao diện SwiftUI theo phong cách Cài đặt hệ thống, tự đổi sáng/tối. Thanh menu hiện V/E, icon chỉ hiện trong Dock khi đang mở cửa sổ cài đặt.

## Bạn gõ, dKey viết

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme-keys-dark.png">
  <img src="docs/images/readme-keys-light.png" width="100%" alt="Bảng phím Telex: aa â, aw ă, ee ê, oo ô, ow ơ, uw ư, dd đ, s sắc, f huyền, r hỏi, x ngã, j nặng, z xoá dấu">
</picture>

| Bạn gõ | Kết quả | Ghi chú |
|---|---|---|
| `Vieejt Nam` · `Vie6t5 Nam` | **Việt Nam** | Telex hoặc VNI |
| `tieengs` · `tieesng` | **tiếng** | bỏ dấu ở đâu cũng được |
| `dduwowngf` · `nguoiwf` | **đường** · **người** | |
| `ddawsk lawsk` | **đắk lắk** | |
| `hoaf` · `thuyr` | **hoà** · **thuỷ** | kiểu mới mặc định, như EVKey (có thể chọn kiểu cũ hòa, thủy) |
| `nhana` · `dayd` | **nhân** · **đay** | gõ mũ, móc, đ ở cuối từ |
| `window` | **window** | giữ nguyên từ tiếng Anh |
| `ass` | **as** | gõ lặp phím để huỷ dấu |

Chi tiết từng quy tắc có trong [đặc tả bộ gõ](docs/telex-spec.md).

## Tính năng

### Tuỳ chọn như EVKey

5 kiểu gõ (Telex, VNI, Simple Telex 1, Simple Telex 2, Telex + VNI), bỏ dấu tự do, đổi dấu mũ/móc trực tiếp (`ă ↔ â`, `ơ ↔ ô`, `ươ ↔ uô`) không cần Backspace, và xoá lùi qua nhiều từ để sửa dấu.

<details>
<summary><b>Xem đủ tuỳ chọn</b></summary>

- **Cách gõ dấu:** kiểu dấu mới (**hoà, thuỷ**) hoặc cũ (**hòa, thủy**), gõ dấu mũ/móc/đ ở cuối từ, phím `[` → **ơ** / `]` → **ư** (có hỗ trợ CapsLock), tự viết hoa đầu câu.
- **Chính tả:** kiểm tra chính tả, tự khôi phục từ tiếng Anh gõ sai, cho phép `f, j, w, z` ở đầu từ.
- **Phím trả lại từ vừa gõ** (mặc định `Esc`, đổi hoặc tắt ở trang Gõ phím): hoàn nhanh từ bị đổi sai như `test → tét → test`.
- **Trình duyệt, Spotlight:** chống lỗi dấu khi ô nhập tự gợi ý chữ, riêng cho Spotlight (Accessibility API), Chrome/Arc/Brave/Edge, Safari/Firefox và Excel, không chèn ký tự phụ vào Terminal hay trình soạn code.
</details>

### Gõ tắt

Tự khớp hoa/thường (`kh` → không, `Kh` → Không, `KH` → KHÔNG), có tuỳ chọn chạy cả khi đang gõ tiếng Anh, nhập/xuất file bảng gõ tắt `evkmacro.txt` của EVKey.

### Theo từng ứng dụng

Tự nhớ chế độ Việt/Anh cho từng ứng dụng, và một danh sách ứng dụng luôn gõ tiếng Anh (Terminal, trình soạn code, game…).

### Phím chuyển Việt / Anh

Mặc định là **⌃⇧** (Control + Shift), đổi được sang tổ hợp bất kỳ như **⌃⌥Space**. Với tổ hợp chỉ gồm phím bổ trợ:

- Bấm nhanh ⌃⇧ rồi thả là đổi một lần.
- Giữ ⌃ rồi nhấp nhả ⇧ thì mỗi lần nhả ⇧ là đổi một lần.
- Khi bạn dùng phím tắt khác như ⌃⇧T, dKey không đổi nhầm.

Trên thanh menu, chữ **V** là đang gõ tiếng Việt, chữ **E** là tiếng Anh. Nếu dKey thiếu quyền Trợ năng, biểu tượng chuyển sang hình cảnh báo.

### Tự cập nhật

Mỗi ngày dKey kiểm tra GitHub một lần. Khi có bản mới, biểu tượng trên thanh menu hiện thêm một chấm và menu có mục **Có bản cập nhật…**. Bạn cũng có thể bấm **Kiểm tra ngay** ở trang Chung bất cứ lúc nào, hoặc tắt việc tự kiểm tra. Mỗi bản cập nhật đều được ký số, nên dKey chỉ cài bản do chính dự án phát hành.

### Khởi động cùng máy

Bật **Mở dKey khi đăng nhập** ở trang Chung.

## Chuyển từ EVKey, Unikey hay OpenKey

| Bạn quen | Trong dKey |
|---|---|
| Kiểu gõ | Telex, VNI, Simple Telex 1, Simple Telex 2, Telex + VNI |
| Vị trí dấu | Kiểu mới **hoà, thuỷ** mặc định như EVKey, hoặc kiểu cũ **hòa, thủy** |
| Phím chuyển | ⌃⇧ như EVKey, đổi được sang tổ hợp bất kỳ |
| Gõ tắt | Nhập và xuất file `evkmacro.txt` của EVKey, tự khớp hoa/thường |
| Theo từng ứng dụng | Tự nhớ Việt/Anh cho từng app, danh sách app luôn gõ tiếng Anh |
| Tiện ích nhỏ | `[` thành ơ, `]` thành ư; tự khôi phục từ tiếng Anh; tự viết hoa đầu câu; phím trả lại từ vừa gõ |
| Trình duyệt, Spotlight | Chống lỗi dấu khi ô nhập tự gợi ý chữ |

## Ba icon, một chữ đ

<p align="center"><img src="docs/images/icons.png" width="520" alt="Ba icon dKey: Đỏ, Than chì và Trắng"></p>

Chọn **Đỏ**, **Than chì** hoặc **Trắng** ở mục **Biểu tượng ứng dụng** trong trang Chung. Icon đổi ngay trong Finder.

## Cài đặt

**Yêu cầu:** macOS 14 Sonoma trở lên, máy Mac chip Apple Silicon (M1 trở lên).

1. **Tải dKey:** tải file `dKey-x.y.z.dmg` ở trang [Releases](https://github.com/ninhhaidang/dkey/releases/latest), mở ra và kéo **dKey** vào **Applications**.
2. **Mở lần đầu:** macOS chặn vì app chưa được Apple notarize. Xem [cách mở](#câu-hỏi-thường-gặp) bên dưới.
3. **Cấp quyền Trợ năng:** bấm biểu tượng dKey trên thanh menu, chọn **Cấp quyền Trợ năng…**, rồi bật dKey trong danh sách.

Xong. dKey bật sẵn tiếng Việt, bấm **⌃⇧** để chuyển sang tiếng Anh và ngược lại.

## Câu hỏi thường gặp

<details>
<summary><b>macOS báo không thể mở dKey</b></summary>

dKey chưa được Apple notarize nên macOS chặn ở lần mở đầu tiên. Có hai cách mở:

- Vào **Cài đặt hệ thống › Quyền riêng tư & Bảo mật**, kéo xuống dưới và bấm **Vẫn mở**.
- Hoặc chạy lệnh sau trong Terminal:
  ```sh
  xattr -dr com.apple.quarantine /Applications/dKey.app
  ```
</details>

<details>
<summary><b>Đã cấp quyền Trợ năng nhưng vẫn không gõ được tiếng Việt</b></summary>

Thường gặp sau khi cập nhật dKey hoặc đổi icon. Vào **Cài đặt hệ thống › Quyền riêng tư & Bảo mật › Trợ năng**, xoá dKey khỏi danh sách bằng nút **−**, rồi mở lại dKey và cấp quyền lại.
</details>

<details>
<summary><b>Gõ trong thanh địa chỉ trình duyệt bị lặp chữ</b></summary>

Bật **Chống lỗi dấu khi ô nhập tự gợi ý chữ** ở trang Nâng cao (mặc định đã bật). Nếu gặp ký tự lạ trong một app nào đó, hãy thử tắt tuỳ chọn này.
</details>

<details>
<summary><b>dKey có gửi gì lên mạng không?</b></summary>

Không. Mọi phím chỉ được xử lý trên máy. Kết nối mạng duy nhất là mỗi ngày hỏi GitHub một lần xem có bản mới, bạn tắt được ở trang Chung.
</details>

<details>
<summary><b>dKey có chạy trên máy Intel không?</b></summary>

Chưa. Bản phát hành hiện chỉ dành cho máy Apple Silicon.
</details>

<details>
<summary><b>Cập nhật từ bản 1.0.x thế nào?</b></summary>

Các bản 1.0.x chưa có chức năng tự cập nhật. Bạn tải bản mới nhất ở trang [Releases](https://github.com/ninhhaidang/dkey/releases/latest) và kéo đè lên bản cũ trong Applications một lần. Từ bản 1.1.0 trở đi, dKey tự cập nhật.
</details>

<details>
<summary><b>Gỡ cài đặt thế nào?</b></summary>

Chọn **Thoát dKey** trên thanh menu, xoá `dKey.app` khỏi thư mục Applications, rồi xoá dKey khỏi danh sách Trợ năng trong Cài đặt hệ thống.
</details>

## Phát triển

Cần Xcode Command Line Tools (`xcode-select --install`). Không cần Xcode.

```sh
./build.sh                  # build dKey.app (lần đầu tự tải Sparkle về build/sparkle)
open dKey.app

# chạy toàn bộ test
swiftc -O Sources/Telex.swift Sources/Hotkey.swift Sources/Macro.swift Sources/AppRules.swift Tests/*.swift -o /tmp/dkey-tests && /tmp/dkey-tests

scripts/screenshots.sh      # chụp lại ảnh cửa sổ cài đặt trong docs/images
scripts/readme-art.html     # banner và bảng phím của README (mở bằng trình duyệt, chụp ở 2x)
scripts/make-dmg.sh         # đóng gói build/rel/dKey-x.y.z.dmg
scripts/release.sh notes.md # phát hành: build, ký bản cập nhật, tạo appcast.xml và GitHub Release
```

| Thư mục | Nội dung |
|---|---|
| `Sources/Telex.swift` | Bộ gõ Telex / VNI / Simple Telex, là hàm thuần nên test được độc lập |
| `Sources/Macro.swift` | Bảng gõ tắt (Macro) và nhập/xuất định dạng EVKey |
| `Sources/AppRules.swift` | Nhớ Việt/Anh theo app, danh sách loại trừ và chiến lược sửa gợi ý tự điền |
| `Sources/Hotkey.swift` | Nhận phím tắt chỉ gồm phím bổ trợ (như ⌃⇧) |
| `Sources/main.swift` | Bắt phím qua event tap, Spotlight AX, thanh menu |
| `Sources/Settings.swift` | Cửa sổ cài đặt viết bằng SwiftUI |
| `Tests/` | Bộ test, cũng là đặc tả chạy được của bộ gõ |
| `docs/index.html` | Trang chủ [dkey.ninhhaidang.com](https://dkey.ninhhaidang.com) |
| `scripts/` | Vẽ icon, chụp ảnh màn hình, đóng gói và phát hành |

Mỗi lần push hoặc mở pull request, GitHub Actions chạy test và build app.

Gặp lỗi gõ sai? Hãy [mở issue](https://github.com/ninhhaidang/dkey/issues/new), ghi rõ bạn đã gõ những phím nào, kết quả nhận được và kết quả mong muốn.

## Ủng hộ

Nếu dKey giúp ích cho bạn, hãy tặng repo một sao hoặc mời mình một ly cà phê:

<a href="https://buymeacoffee.com/ninhhaidang"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" height="48" alt="Buy me a coffee"></a>

## Cảm ơn

Cách gõ của dKey được đối chiếu với [OpenKey](https://github.com/tuyenvm/OpenKey).

## Giấy phép

dKey là phần mềm mã nguồn mở theo [giấy phép MIT](LICENSE).

<div align="center">

<img src="docs/images/icon.png" width="128" alt="Icon dKey">

# dKey

**Bộ gõ tiếng Việt native gọn nhẹ, trải nghiệm chuẩn EVKey cho macOS**

[![Phiên bản](https://img.shields.io/github/v/release/ninhhaidang/dkey?label=phi%C3%AAn%20b%E1%BA%A3n&color=E63946)](https://github.com/ninhhaidang/dkey/releases/latest)
[![CI](https://github.com/ninhhaidang/dkey/actions/workflows/ci.yml/badge.svg)](https://github.com/ninhhaidang/dkey/actions/workflows/ci.yml)
[![Lượt tải](https://img.shields.io/github/downloads/ninhhaidang/dkey/total?label=l%C6%B0%E1%BB%A3t%20t%E1%BA%A3i)](https://github.com/ninhhaidang/dkey/releases)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-M1%2B-555555)
[![Giấy phép MIT](https://img.shields.io/badge/gi%E1%BA%A5y%20ph%C3%A9p-MIT-blue)](LICENSE)

[**⬇ Tải dKey**](https://github.com/ninhhaidang/dkey/releases/latest) · [Tính năng](#tính-năng) · [Cài đặt](#cài-đặt) · [Câu hỏi thường gặp](#câu-hỏi-thường-gặp)

<br>

<img src="docs/images/settings-general-light.png" width="720" alt="Cửa sổ cài đặt của dKey">

</div>

## Vì sao chọn dKey

- **Gõ đúng:** bộ gõ được kiểm thử với hơn 180 nghìn trường hợp (cả Telex và VNI), sinh từ hơn 14 nghìn âm tiết tiếng Việt với nhiều cách gõ khác nhau.
- **Nhẹ:** cả app khoảng 4 MB, viết bằng Swift, chỉ dùng một thư viện ngoài là [Sparkle](https://sparkle-project.org) để tự cập nhật, không có icon trong Dock.
- **Riêng tư:** dKey không thu thập dữ liệu. Mọi phím bạn gõ chỉ được xử lý trên máy. Kết nối mạng duy nhất là mỗi ngày hỏi GitHub một lần xem có bản mới không, và bạn tắt được.
- **Hợp với macOS:** giao diện SwiftUI theo phong cách Cài đặt hệ thống, tự đổi theo chế độ sáng và tối.

## Tính năng

### Gõ tiếng Việt tự nhiên (chuẩn EVKey)

Hỗ trợ đầy đủ **Telex**, **VNI**, **Simple Telex 1**, **Simple Telex 2**, và **Telex + VNI**. Bạn có thể bỏ dấu tự do, đổi dấu mũ/móc trực tiếp (`ă ↔ â`, `ơ ↔ ô`, `ươ ↔ uô`) không cần Backspace, và xoá lùi qua nhiều từ để sửa dấu.

| Bạn gõ | Kết quả |
|---|---|
| `Vieejt Nam` / `Vie6t5 Nam` | Việt Nam |
| `tieengs` hoặc `tieesng` | tiếng |
| `dduwowngf`, `nguoiwf`, `muwowngo` | đường, người, muông |
| `hoaf`, `thuyr` | hoà, thuỷ (kiểu mới mặc định như EVKey) hoặc hòa, thủy (kiểu cũ) |
| `ddawsk lawsk`, `huow` | đắk lắk, huơ |
| `ass` | as (gõ lặp phím để huỷ dấu) |
| `window`, `google` | giữ nguyên khi gõ xong từ |

Chi tiết từng quy tắc có trong [đặc tả bộ gõ của dKey](docs/telex-spec.md).

### Tuỳ chỉnh đầy đủ như EVKey

<img src="docs/images/settings-typing-light.png" width="620" alt="Trang Gõ phím">

- **5 kiểu gõ:** Telex, VNI, Simple Telex 1, Simple Telex 2, Telex + VNI.
- **Bỏ dấu & chính tả:** kiểu dấu mới (**hoà, thuỷ**) hoặc cũ (**hòa, thủy**), đặt dấu tự do, kiểm tra chính tả, cho phép `f, j, w, z` làm phụ âm đầu, phím `[` → **ơ** / `]` → **ư** (có hỗ trợ CapsLock), tự khôi phục từ tiếng Anh, tự viết hoa đầu câu.
- **Phím trả lại từ vừa gõ** (mặc định `Esc`, có thể đổi hoặc tắt ở trang Gõ phím): hoàn nhanh từ bị đổi sai như `test → tét → test`.
- **Gõ tắt (Macro):** tự khớp hoa/thường thông minh, có tuỳ chọn chạy ngay cả khi tắt tiếng Việt, hỗ trợ nhập/xuất file bảng gõ tắt `evkmacro.txt` của EVKey.
- **Theo từng ứng dụng:** tự nhớ chế độ Việt/Anh cho từng ứng dụng (Smart Switch), danh sách loại trừ ứng dụng, và sửa lỗi gợi ý tự điền riêng cho Spotlight (Accessibility API), Chrome/Arc/Brave/Edge, Safari/Firefox/Rider và Excel mà không chèn ký tự phụ vào Terminal hay trình soạn thảo.

### Phím tắt chuyển Việt / Anh

Mặc định là **⌃⇧** (Control + Shift). Bạn có thể đổi sang tổ hợp bất kỳ, như **⌃⌥Space**. Với tổ hợp chỉ gồm phím bổ trợ:

- Bấm nhanh ⌃⇧ rồi thả là đổi một lần.
- Giữ ⌃ rồi nhấp nhả ⇧ thì mỗi lần nhả ⇧ là đổi một lần.
- Khi bạn dùng phím tắt khác như ⌃⇧T, dKey không đổi nhầm.

Trên thanh menu, chữ **V** là đang gõ tiếng Việt, chữ **E** là tiếng Anh. Nếu dKey thiếu quyền Trợ năng, biểu tượng chuyển sang hình cảnh báo.

### Ba icon để chọn

<p align="center"><img src="docs/images/icons.png" width="520" alt="Ba icon Đỏ, Than chì, Trắng"></p>

Chọn icon **Đỏ**, **Than chì** hoặc **Trắng** ở mục **Biểu tượng ứng dụng** trong trang Chung. Icon đổi ngay trong Finder.

### Khởi động cùng máy

Bật một công tắc ở trang Chung là dKey tự mở mỗi khi bạn đăng nhập.

### Tự cập nhật

Mỗi ngày dKey kiểm tra GitHub một lần. Khi có bản mới, biểu tượng trên thanh menu hiện thêm một chấm và menu có mục **Có bản cập nhật…**. Bấm vào để xem có gì mới rồi cài, dKey tự mở lại sau khi cài. Bạn cũng có thể chọn **Kiểm tra cập nhật…** bất cứ lúc nào, hoặc tắt việc tự kiểm tra ở trang Chung. Mỗi bản cập nhật đều được ký số, nên dKey chỉ cài bản do chính dự án phát hành.

## Cài đặt

**Yêu cầu:** macOS 14 Sonoma trở lên, máy Mac chip Apple Silicon (M1 trở lên).

1. Tải file `dKey-x.y.z.dmg` mới nhất ở trang [Releases](https://github.com/ninhhaidang/dkey/releases/latest).
2. Mở file DMG và kéo **dKey** vào thư mục **Applications**.
3. Mở dKey. Lần đầu mở, macOS sẽ chặn vì app chưa được Apple notarize. Xem cách mở ở [Câu hỏi thường gặp](#câu-hỏi-thường-gặp) bên dưới.
4. Cấp quyền **Trợ năng** (Accessibility) để dKey đọc được phím bạn gõ. Bấm biểu tượng dKey trên thanh menu, chọn **Cấp quyền Trợ năng…**, rồi bật dKey trong danh sách.

Xong. dKey bật sẵn chế độ tiếng Việt, bấm **⌃⇧** để chuyển sang tiếng Anh và ngược lại.

## Câu hỏi thường gặp

<details>
<summary><b>macOS báo không thể mở dKey</b></summary>

dKey chưa được Apple notarize nên macOS chặn ở lần mở đầu tiên. Có hai cách mở:

- Vào **Cài đặt hệ thống → Quyền riêng tư & Bảo mật**, kéo xuống dưới và bấm **Vẫn mở**.
- Hoặc chạy lệnh sau trong Terminal:
  ```sh
  xattr -dr com.apple.quarantine /Applications/dKey.app
  ```
</details>

<details>
<summary><b>Đã cấp quyền Trợ năng nhưng vẫn không gõ được tiếng Việt</b></summary>

Thường gặp sau khi cập nhật dKey hoặc đổi icon. Vào **Cài đặt hệ thống → Quyền riêng tư & Bảo mật → Trợ năng**, xoá dKey khỏi danh sách bằng nút **−**, rồi mở lại dKey và cấp quyền lại.
</details>

<details>
<summary><b>Gõ trong thanh địa chỉ trình duyệt bị lặp chữ</b></summary>

Bật **Chống lỗi dấu khi ô nhập tự gợi ý chữ** ở trang Nâng cao (mặc định đã bật). Nếu gặp ký tự lạ trong một app nào đó, hãy thử tắt tuỳ chọn này.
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

scripts/screenshots.sh      # chụp lại ảnh trong docs/images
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
| `scripts/` | Vẽ icon, chụp ảnh màn hình, đóng gói và phát hành |

Mỗi lần push hoặc mở pull request, GitHub Actions chạy test và build app.

Gặp lỗi gõ sai? Hãy [mở issue](https://github.com/ninhhaidang/dkey/issues/new), ghi rõ bạn đã gõ những phím nào, kết quả nhận được và kết quả mong muốn.

## Ủng hộ

Nếu dKey giúp ích cho bạn, hãy tặng repo một ⭐ hoặc mời mình một ly cà phê:

<a href="https://buymeacoffee.com/ninhhaidang"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" height="48" alt="Buy me a coffee"></a>

## Cảm ơn

Cách gõ của dKey được đối chiếu với [OpenKey](https://github.com/tuyenvm/OpenKey).

## Giấy phép

dKey là phần mềm mã nguồn mở theo [giấy phép MIT](LICENSE).

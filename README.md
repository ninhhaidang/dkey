# dKey

Bộ gõ tiếng Việt kiểu Telex cho macOS. dKey nằm trên thanh menu và không có icon trong Dock.

- Gõ Telex theo chuẩn OpenKey. Đặc tả chi tiết ở [docs/telex-spec.md](docs/telex-spec.md).
  - Được bỏ dấu tự do: `tieengs`, `tieesng` đều ra **tiếng**.
  - Gõ lặp phím để huỷ dấu: `ass` ra **as**.
  - Từ tiếng Anh được tự khôi phục khi gõ xong, ví dụ `window`, `google`.
- Đặt dấu kiểu cũ (**hòa**, **thủy**) là mặc định. Có thể chuyển sang kiểu mới (**hoà**, **thuỷ**).
- Gõ được phụ âm cuối `k`: gõ `ddawsk` ra **đắk** (Đắk Lắk).
- Sửa lỗi gõ trong ô có gợi ý tự điền, như thanh địa chỉ trình duyệt hay Excel.
- Phím tắt chuyển Việt / Anh mặc định là **⌃⌥Space**. Có thể đổi, kể cả sang tổ hợp chỉ gồm phím bổ trợ như ⌃⇧.
- Có tuỳ chọn khởi động cùng máy, và 3 icon để chọn: Đỏ, Than chì, Trắng.

## Cài đặt

Yêu cầu macOS 14 trở lên, máy Apple Silicon (M1 trở lên).

1. Tải `dKey-1.0.1.dmg` ở trang [Releases](https://github.com/ninhhaidang/dkey/releases), mở file rồi kéo `dKey.app` vào thư mục **Applications**.
2. Mở dKey. Bản này chưa được Apple notarize, nên lần đầu mở macOS sẽ chặn. Có hai cách mở:
   - Vào **Cài đặt hệ thống → Quyền riêng tư & Bảo mật**, kéo xuống và bấm **Vẫn mở**.
   - Hoặc chạy lệnh sau trong Terminal:
     ```sh
     xattr -dr com.apple.quarantine /Applications/dKey.app
     ```
3. Cấp quyền **Trợ năng** (Accessibility). dKey cần quyền này để đọc phím bạn gõ. Mở menu dKey trên thanh menu, chọn **Cấp quyền Trợ năng…**, rồi bật dKey trong danh sách.

Khi dKey đã chạy, biểu tượng **V** trên thanh menu là đang gõ tiếng Việt, **E** là tiếng Anh. Nếu biểu tượng chuyển sang hình cảnh báo, dKey đang thiếu quyền Trợ năng.

## Cài đặt trong app

Mở menu dKey và chọn **Cài đặt…** (⌘,). Cửa sổ cài đặt có 5 mục:

| Mục | Nội dung |
|---|---|
| Chung | Khởi động cùng máy, trạng thái quyền Trợ năng, phím chuyển Việt / Anh |
| Gõ phím | Kiểu đặt dấu, tự khôi phục từ tiếng Anh, gõ `[` `]` thành ơ ư |
| Biểu tượng | Chọn icon Đỏ, Than chì hoặc Trắng |
| Nâng cao | Sửa lỗi ô có gợi ý tự điền |
| Giới thiệu | Phiên bản |

Đổi icon có thể khiến macOS đòi cấp lại quyền Trợ năng.

## Tự build từ mã nguồn

Cần Xcode Command Line Tools (`xcode-select --install`).

```sh
./build.sh        # tạo dKey.app
open dKey.app
```

Chạy bộ test của bộ gõ (khoảng 150 nghìn trường hợp):

```sh
swiftc -O Sources/Telex.swift Sources/Hotkey.swift Tests/*.swift -o /tmp/dkey-tests && /tmp/dkey-tests
```

Cấu trúc mã nguồn:

- `Sources/Telex.swift`: bộ gõ Telex, là hàm thuần nên test được độc lập.
- `Sources/main.swift`: bắt phím qua event tap, thanh menu.
- `Sources/Hotkey.swift`: nhận phím tắt chỉ gồm phím bổ trợ (như ⌃⇧).
- `Sources/Settings.swift`: cửa sổ cài đặt viết bằng SwiftUI.
- `scripts/make-icons.swift`: vẽ 3 icon của app.

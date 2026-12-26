# Kiểm tra tay dKey

Bật dKey (chế độ V), gõ từng dòng trong mỗi app. Điền OK hoặc mô tả lỗi. App nào lỗi thì mở issue mới.

## Đoạn gõ mẫu

| Gõ | Kết quả mong đợi |
|---|---|
| `vieetj nguowif dduwocj` | `việt người được` |
| `aaa` | `aa` (hoàn lại dấu mũ) |
| `window␣` | `window ` |
| `google.` | `google.` |
| `text` rồi Enter | `text` rồi xuống dòng |
| `vieet`, ⌫, `tj` | `việt` |
| `toan`, ␣, ⌫, `s` | `toán` (mở lại từ cũ) |
| `window`, ␣, ⌫, `s` | `windows` (mở lại từ đã khôi phục, vẫn là chữ thô) |
| `vieet`, ␣, ⌫, `j` | `việt` |
| `toan, `, ⌫⌫, `s` | `toán` (xoá qua dấu phẩy và dấu cách) |
| `toan.`, ⌫, `s` | `toán` |
| `text`, ␣, ⌫⌫ | `tex` (xoá lùi từ đã khôi phục không đổi sang tiếng Việt) |
| `khoongd`, ␣, ⌫⌫, `g` | `không` |
| `Ddawsk Lawsk` | `Đắk Lắk` |
| `hoaf` (kiểu mới, mặc định) | `hoà` |
| `hoaf` (chọn `hòa, thủy` ở Vị trí dấu thanh trong Cài đặt) | `hòa` |
| `hoans`, ⌫, `f` (kiểu cũ) | `hòa` |
| `we␣`, `book␣`, `message␣`, `window_size` | giữ nguyên tiếng Anh |
| `dd␣`, `DDN␣` | `đ `, `ĐN ` |
| `windowConfigurationManager␣` | giữ nguyên, không mất chữ (dài hơn 20 ký tự) |

Hệ thống (làm một lần):
- Giữ ⌃⇧ rồi bấm chuột, thả phím: không đổi Việt/Anh. Giữ phím tắt tổ hợp (vd ⌃⌥Space): chỉ đổi một lần.
- Gõ dở `vie`, vuốt sang Space khác sang app khác, gõ `e`: không xoá chữ của app mới.
- Tắt quyền Trợ năng của dKey khi đang chạy: trong vài giây biểu tượng chuyển sang cảnh báo, bàn phím vẫn gõ bình thường. Bật lại: tự chạy tiếp, không cần mở lại app.
- Mở dKey.app lần thứ hai: bản cũ thoát, chỉ còn một biểu tượng.
- Trong Cài đặt, bấm **Đổi…** phím tắt rồi đóng cửa sổ Cài đặt hoặc chuyển sang tab khác: biểu tượng hết nhấp nháy và bàn phím gõ lại bình thường. Khi chưa cấp quyền Trợ năng, nút **Đổi…** bị vô hiệu hoá.

Riêng Chrome/Safari: gõ `vieetj` vào thanh địa chỉ khi đang có gợi ý tự điền, phải ra đúng `việt`, không dính phần gợi ý.

## Kết quả

| App | Thanh địa chỉ | Ô nhập / văn bản | Restore (`window␣`, Enter) | ⌫ trong từ | ⌫ qua dấu cách | Ghi chú |
|---|---|---|---|---|---|---|
| Chrome (thanh địa chỉ + ô nhập web) | | | | | | |
| Safari | | | | | | |
| VS Code | | | | | | |
| Terminal | | | | | | |
| iTerm | | | | | | |
| Messages | | | | | | |
| Zalo | | | | | | |
| Notes | | | | | | |

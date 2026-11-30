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
| `vieet`, ␣, ⌫, `j` | `việt` (mở lại từ cũ) |
| `window`, ␣, ⌫ | `window` (chỉ xoá dấu cách, không mở lại từ) |
| `Ddawks Lawks` | `Đắk Lắk` |
| `hoaf` (kiểu cũ, mặc định) | `hòa` |
| `hoaf` (bỏ chọn kiểu cũ trong Cài đặt) | `hoà` |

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

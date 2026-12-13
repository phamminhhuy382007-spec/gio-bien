# DECISIONS

Ghi các quyết định tự chọn khi GDD không nói rõ. Đọc file này trước khi làm tiếp.

## Tiến độ
- Mốc 0: xong (2026-12-13).

## Môi trường
- Godot **4.8.stable.official.6b1d9928d** (bản thường), đặt tại `C:\Tools\Godot\` (`godot.exe` + `godot_console.exe`). Tải từ GitHub releases của godotengine với sự đồng ý của người dùng vì máy chưa có Godot.
- GUT **9.7.1**. README của GUT ghi hỗ trợ tới Godot 4.7.x; đã chạy thử trên 4.8 và test pass, nên giữ.
- Thư mục dự án: `C:\Users\Pham Minh Huy\Claude Game\gio-bien`.

## Kiến trúc
- Autoload `Logger` trong GDD đổi tên thành **`GameLog`** (`scripts/autoload/game_log.gd`) vì Godot 4.5+ đã có lớp dựng sẵn tên `Logger`.
- Theme chung: `assets/theme.tres`, font mặc định Be Vietnam Pro Regular, cỡ 20px. Đặt qua `gui/theme/custom`.
- Lưu game: `JSON.from_native` / `JSON.to_native` để số nguyên (kể cả trạng thái RNG int64) không bị đổi thành float khi nạp lại.
- Hàm định dạng chữ/tiền thuần (`scripts/sim/texts.gd`, lớp `Texts`) để sim và test dùng được mà không cần autoload.
- Cảnh báo kiểu: bật `untyped_declaration` ở mức cảnh báo; tắt các cảnh báo "unsafe_*" vì dữ liệu JSON là Variant, bật lên sẽ quá ồn.

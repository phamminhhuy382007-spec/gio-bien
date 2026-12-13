# DECISIONS

Ghi các quyết định tự chọn khi GDD không nói rõ. Đọc file này trước khi làm tiếp.

## Tiến độ
- Mốc 0: xong (2026-12-13), trên nhánh `main`.
- Mốc 1: **đang làm dở**, trên nhánh `wip-moc-1` (chưa gộp vào main). Dừng 2026-12-13 vì đổi máy.
  - Đã viết (chưa chạy thử, có thể còn lỗi cú pháp): toàn bộ `data/*.json`, `scripts/sim/` (rng, data_db, game_state, economy, inventory, bank, choice_model, research, planning, negotiation, festival, endings, scoring, council, competitor_ai, policies, events, town, texts, day_runner, ai/emotion_model, learning/quiz_gen).
  - **Bước tiếp theo:**
    1. Viết `scripts/sim/sim_strategy.gd` (lớp `SimStrategy`, 4 chiến lược idle/default/community/dirty). `DayRunner` đã gọi các hook: `on_morning, on_event, on_tactic, on_evening, on_plan, on_council, on_final_vote, on_offer, on_quiz, on_negative_cash, before_debt_due, on_policy_announced`.
    2. Viết `tools/simulate.gd` (extends SceneTree; tham số `--seed --strategy --days`, thêm `--seeds N` chạy tối đa 10 seed và in bảng tổng kết).
    3. Chạy `godot_console --headless --import` rồi `--quit`, sửa lỗi biên dịch.
    4. Viết ≥ 50 test trong `tests/` theo danh sách Mốc 1 mục 3.
    5. Chạy 4 chiến lược × 10 seed, chỉnh `balance.json` tới khi đạt tiêu chí Mốc 1, ghi lý do vào đây.
    6. Cập nhật `scripts/autoload/game.gd` dùng `DayRunner`, commit "Mốc 1: ...", gộp vào main, push.

## Quyết định Mốc 1 (tạm, sẽ kiểm lại khi chạy cân bằng)
- Sức sống: mẫu số số tiệm là 16 (12 tiệm hiện có + 4 tiệm đã đóng trước khi vào game), không phải 12, để Sức sống ban đầu gần mức "khoảng 30" của GDD; với 12 thì riêng phần tiệm đã > 30. `shop_norm` trong balance.json.
- Lượng khách tính theo ô (khu × phân khúc × giờ) bằng Poisson + logit đa thức; khách tới quầy người chơi thì mô phỏng từng người theo phút (hàng chờ, kiên nhẫn, hết hàng, giá vượt ngân sách).
- Trôi cảm xúc: 4 cảm xúc trôi theo phút như GDD; riêng `trust` của NPC có tên trôi theo giờ game (16 bước/ngày) để "lưu bền", nếu không thì sau 1 ngày trust về lại mức nền.
- Nguồn hàng: giá vốn trong bảng là giá đại lý thành phố; nguồn địa phương đắt hơn 10%; hành động "chuyển toàn bộ sang địa phương" là +8%.
- Phiên cuối: nếu người chơi không trình bày, resort thông qua nguyên trạng. Hải Long vận động làm 2 thành viên −10 với phương án của người chơi (thêm −5 mỗi đề xuất Hải Long đã thông qua trước đó).
- Mở chi nhánh và thử nghiệm A/B chưa làm ở Mốc 1 (để Mốc 3).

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

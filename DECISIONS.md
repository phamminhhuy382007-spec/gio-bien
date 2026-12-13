# DECISIONS

Ghi các quyết định tự chọn khi GDD không nói rõ. Đọc file này trước khi làm tiếp.

## Tiến độ
- Mốc 0: xong (2026-12-13), trên nhánh `main`.
- Mốc 1: xong (2026-12-13, máy mới HUY), gộp vào `main`. Chờ người dùng đồng ý trước khi sang Mốc 2.
  - Kết quả 4 chiến lược × 10 seed (seed 1–10; seed 101–110 cho kết quả tương tự):
    - idle: E5 10/10, trung bình 3,0 tiệm đóng (7/10 seed đóng 4 tiệm; seed nào hội đồng thông qua gói hỗ trợ thì 0–1 tiệm đóng), Sức sống cuối 42.
    - default: không phá sản 10/10, E3 8 + E2 2, Sức sống 52, 1,2 tiệm đóng.
    - community: E1 10/10, Sức sống 67, không tiệm nào đóng, lễ hội diễn ra.
    - dirty: ethicsScore 0 (thấp nhất), Sức sống 33 (< default), E5 10/10.
  - 84 test pass.
- Mốc 2: chưa làm.

## Quyết định Mốc 1
- Sức sống: dùng đúng công thức GDD với mẫu số 12 tiệm (`shop_norm` = 12). Bản tạm trước dùng 16 để Sức sống ban đầu gần "khoảng 30", nhưng với 16 thì nhóm community không thể đạt 65. Riêng phần tiệm của công thức GDD lúc đầu đã là 11/12 × 35 = 32, nên Sức sống ban đầu thực tế khoảng 47, không phải 30. Chấp nhận lệch này để giữ công thức của GDD.
- `localJobsIndex`: lao động địa phương (1 người/tiệm nhỏ đang mở, +1 nếu doanh thu ≥ 1,25 × chi phí cố định, lao động địa phương của quán đối thủ, nhân viên địa phương của người chơi) chia cho mức chuẩn 45.
- `touristIndex`: du khách nền 20/ngày × hệ số dân số; lễ hội để lại hệ số 2,0 cho du khách sau lễ hội; phố đi bộ ×1,3.
- Lễ hội: "communityTrust +10" làm bền bằng cách nâng cả mức nền trust của các NPC có tên thêm 10 (nếu không, trust trôi về nền sau vài ngày).
- Tiệm nhỏ: 4 tiệm yếu (hoa, sách, may, đồ biển) hòa vốn ở Sức sống khoảng 57, tiệm bánh khoảng 52; các tiệm còn lại hòa vốn ở 25–35. Nhờ vậy idle mất 3–4 tiệm, còn người chơi giúp thị trấn thì giữ được.
- Dân số các khu giảm còn 70% so với bản nháp để quán lãi khoảng 400–700 nghìn/ngày: đủ trả nợ nếu chơi tốt, không đủ nếu bỏ mặc (idle trả được khoảng 60–90% nợ).
- Đối thủ: bắt đầu dùng chiêu từ ngày 8 (hồi 2 theo GDD 2.4). Cooldown 3 ngày áp dụng cho từng chiêu và cho mỗi quán đối thủ (mỗi quán tối đa 1 chiêu mỗi 3 ngày), để tránh 2–3 chiêu mỗi ngày.
- `ethicsScore` giới hạn 0–100 (nếu không, phản ứng hợp lệ +5 mỗi lần sẽ đẩy lên 200+).
- Lượng khách tính theo ô (khu × phân khúc × giờ) bằng Poisson + logit đa thức; khách tới quầy người chơi thì mô phỏng từng người theo phút (hàng chờ, kiên nhẫn, hết hàng, giá vượt ngân sách).
- Trôi cảm xúc: 4 cảm xúc trôi theo phút như GDD; riêng `trust` của NPC có tên trôi theo giờ game (16 bước/ngày) để "lưu bền".
- Nguồn hàng: giá vốn trong bảng là giá đại lý thành phố; nguồn địa phương đắt hơn 10%; hành động "chuyển toàn bộ sang địa phương" là +8%.
- Phiên cuối: nếu người chơi không trình bày, resort thông qua nguyên trạng. Hải Long vận động làm 2 thành viên −10 với phương án của người chơi (thêm −5 mỗi đề xuất Hải Long đã thông qua trước đó).
- Mở chi nhánh và thử nghiệm A/B chưa làm ở Mốc 1 (để Mốc 3).
- Chiến lược tự chơi nằm trong `scripts/sim/sim_strategy.gd` (lớp `SimStrategy`), dùng chung cho `tools/simulate.gd`, test và chế độ `--autoplay` ở Mốc 3. `simulate.gd` có thêm `--seeds N` (tối đa 10), `--detail`, `--quiet`.
- Việc để sau: điểm cuối ván hiện ra hạng S ở mọi chiến lược trừ idle vì lợi nhuận/100.000 chiếm phần lớn điểm (khoảng 150–180). Sẽ chỉnh ngưỡng xếp hạng khi cân bằng lối chơi ở Mốc 3.

## Lỗi kỹ thuật đã gặp
- Số trong JSON nạp vào là float, và `Array.has(7)` không khớp `7.0`, nên ngày họp hội đồng và ngày lễ hội không bao giờ chạy. `DataDB._normalize` đổi các danh sách ngày trong `balance.json` thành int.
- `JSON.from_native` làm tròn số thực, nên game nạp lại chạy lệch rất nhỏ so với game gốc. `GameState.to_json` lưu số thực dạng `"x:<16 chữ số hex>"` (đúng từng bit).

## Môi trường
- Godot **4.8.stable.official.6b1d9928d** (bản thường), đặt tại `C:\Tools\Godot\` (`godot.exe` + `godot_console.exe`). Tải từ GitHub releases của godotengine với sự đồng ý của người dùng vì máy chưa có Godot.
- GUT **9.7.1**. README của GUT ghi hỗ trợ tới Godot 4.7.x; đã chạy thử trên 4.8 và test pass, nên giữ.
- Thư mục dự án: máy cũ `C:\Users\Pham Minh Huy\Claude Game\gio-bien`; máy HUY (từ 2026-12-13) `C:\Users\pc\Claude Game`.

## Kiến trúc
- Autoload `Logger` trong GDD đổi tên thành **`GameLog`** (`scripts/autoload/game_log.gd`) vì Godot 4.5+ đã có lớp dựng sẵn tên `Logger`.
- Theme chung: `assets/theme.tres`, font mặc định Be Vietnam Pro Regular, cỡ 20px. Đặt qua `gui/theme/custom`.
- Lưu game: `JSON.from_native` / `JSON.to_native` để số nguyên (kể cả trạng thái RNG int64) không bị đổi thành float khi nạp lại.
- Hàm định dạng chữ/tiền thuần (`scripts/sim/texts.gd`, lớp `Texts`) để sim và test dùng được mà không cần autoload.
- Cảnh báo kiểu: bật `untyped_declaration` ở mức cảnh báo; tắt các cảnh báo "unsafe_*" vì dữ liệu JSON là Variant, bật lên sẽ quá ồn.

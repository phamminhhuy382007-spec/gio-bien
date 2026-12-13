# GDD v3 – "Gió Biển: Quán Của Bà" / "Breezy Bay: Grandma's Shop"
Game mô phỏng kinh doanh 3D có cốt truyện, mang tính giáo dục. Engine Godot 4, xuất bản Android và Web. Tài liệu này là đặc tả đầy đủ để dựng bản MVP.

## 0. Hướng dẫn cho người lập trình (Claude Code)
- Làm theo các mốc ở mục 22, đúng thứ tự. Xong mỗi mốc: chạy toàn bộ tiêu chí của mốc, sửa tới khi đạt, rồi mới sang mốc sau.
- Bạn không nhìn được màn hình. Mọi tiêu chí có nhãn **[NGƯỜI KIỂM TRA]** cần người dùng mở Godot xem. Cuối mỗi mốc, liệt kê các mục đó thành danh sách việc cần kiểm tra, ghi rõ mở scene nào, bấm gì, mong thấy gì.
- Chỗ nào tài liệu không nói rõ: chọn cách đơn giản nhất, nhẹ nhất cho điện thoại yếu, và ghi vào `DECISIONS.md`.
- Mọi hằng số cân bằng (giá, hệ số, ngưỡng) đặt trong `data/balance.json`, không viết cứng trong code.
- Code dùng GDScript có kiểu tĩnh (static typing), tên biến, hàm, file bằng tiếng Anh. Mọi chữ hiển thị đi qua hệ thống dịch (mục 17).
- Chi phí 0đ: không backend, không dịch vụ trả phí, chỉ dùng thư viện và font có giấy phép mở (MIT, CC0, OFL). Ghi giấy phép vào `CREDITS.md`.

---

## 1. Tổng quan

| Mục | Nội dung |
|---|---|
| Thể loại | Mô phỏng kinh doanh 3D có cốt truyện, góc nhìn người thứ ba, đi lại tự do trong một thị trấn nhỏ |
| Phong cách | Low-poly, màu pastel, cảm giác ấm áp. Dựng hoàn toàn bằng code từ khối cơ bản, không cần file model |
| Nền tảng | Android (APK/AAB) và Web (HTML5). Cùng một project Godot |
| Ngôn ngữ | Tiếng Việt hoặc tiếng Anh, chọn lúc mở game lần đầu, đổi được trong Cài đặt |
| Người chơi | Từ 12 tuổi trở lên |
| Thời lượng | 28 ngày trong game (4 hồi, mỗi hồi 1 tuần), khoảng 2–3 giờ. Tự lưu mỗi tối, hợp với chơi từng đoạn ngắn trên điện thoại |
| Bối cảnh | Thị trấn biển hư cấu Gió Biển (Breezy Bay). Chính sách, thuế, tổ chức trong game đều hư cấu và giản lược; màn Giới thiệu có ghi chú điều này |

**Một câu:** Người chơi về quê nhận lại quán nước của bà vừa mất, kèm khoản nợ ngân hàng. Trong 28 ngày, họ phải cứu quán khỏi bị thu hồi và cùng lúc vực dậy thị trấn đang chết dần, trước khi hội đồng thị trấn bỏ phiếu cho một dự án resort sẽ xóa sổ khu chợ.

**Mục tiêu học tập** (sau khi chơi, người chơi làm được):
1. Tính doanh thu, chi phí, lợi nhuận, biên lợi nhuận, điểm hòa vốn, lãi vay.
2. Thu thập dữ liệu thị trường, hiểu cỡ mẫu, sai số, thiên lệch mẫu.
3. Chia phân khúc khách, chọn phân khúc mục tiêu.
4. Lập kế hoạch có chỉ tiêu đo được, so kế hoạch với thực tế.
5. Nhận diện chiêu trò cạnh tranh, chọn phản ứng hợp pháp và có đạo đức.
6. Ước tính tác động của chính sách lên chi phí, doanh thu.
7. Hiểu hiệu ứng lan tỏa: một doanh nghiệp sống khỏe phụ thuộc vào cả khu kinh tế quanh nó.
8. Dùng dữ liệu làm bằng chứng để thuyết phục người ra quyết định.
9. Đàm phán và tái cơ cấu nợ ở mức cơ bản.

---

## 2. Cốt truyện

### 2.1 Bối cảnh
Gió Biển từng là thị trấn đông vui nhờ chợ cá và lễ hội biển mỗi năm. Ba năm trước lễ hội bị dừng. Người trẻ lên thành phố, chợ vắng dần, 4 cửa hàng đã đóng cửa. Tập đoàn Hải Long (Hai Long Group) muốn mua khu chợ và các lô quanh đó để xây resort, hứa tạo việc làm. Chuỗi cà phê The Corner của Hải Long sắp mở ở thị trấn.

Nhân vật chính (người chơi đặt tên, chọn 1 trong 4 bộ màu trang phục; mọi hội thoại xưng hô trung tính, ví dụ bà gọi "cháu", người khác gọi "bạn"/"cậu ấy" tránh dùng, dùng tên) là sinh viên kinh tế năm cuối ở thành phố. Bà Sáu, bà của nhân vật, vừa mất, để lại:
- **Quán Gió**: quán nước nhỏ ở rìa khu chợ.
- **Khoản nợ 20.000.000đ** với ngân hàng, đến hạn tối ngày 28.
- **Cuốn sổ tay kinh doanh** viết tay (trong game là Sổ tay kiến thức, viết bằng giọng của bà).
- **8 lá thư** giấu trong quán, mở dần theo cốt truyện.

### 2.2 Bí mật dần lộ ra
Bà nợ ngân hàng một phần vì đã cho nhiều tiểu thương trong chợ vay không lấy lãi để họ khỏi đóng cửa. Bà là người giữ mạng lưới tiểu thương: kết nối nhà cung cấp, giới thiệu khách cho nhau, và từng là người tổ chức lễ hội biển. Khi bà ốm, mạng lưới rã ra và lễ hội dừng. Người chơi hiểu ra rằng cứu quán của bà và cứu thị trấn là cùng một việc.

### 2.3 Nhân vật chính (NPC có tên, mỗi người có mô hình cảm xúc, mục 15)

| Tên | Vai trò | Quan hệ với cốt truyện |
|---|---|---|
| Bà Sáu | Đã mất. Xuất hiện qua thư và sổ tay | Giọng dẫn chuyện, người thầy |
| Chú Năm | Ngư dân, nhà cung cấp nước dừa và cá | Bạn cũ của bà, nghi ngờ người chơi lúc đầu |
| Cô Hạnh | Chủ Cà Phê Sóng, đối thủ | Nợ bà 8.000.000đ. Nếu quán cô sống được, cô trả dần |
| Tuấn | Chủ Trà Sữa Mây, đối thủ trẻ | Cũng vừa về quê. Có thể thành đối thủ gay gắt hoặc đối tác |
| Chị Vy | Quản lý The Corner (của Hải Long) | Bị công ty mẹ ép chỉ tiêu, không phải người xấu |
| Ông Đức | Đại diện Hải Long | Người đề nghị mua lại quán |
| Ông Bảo | Chủ tịch thị trấn | Chủ trì họp hội đồng |
| Bà Lan, thầy Minh, chị Thu, anh Khôi | Thành viên hội đồng (cùng ông Bảo là 5 người) | Mỗi người quan tâm một thứ: việc làm, giáo dục, môi trường, ngân sách |
| Anh Quang | Nhân viên tín dụng ngân hàng | Quản lý khoản nợ, có thể tái cơ cấu |
| Tú, Mai, Hùng, Ngọc, Khang, Lily | Nhân viên có thể thuê (mục 9.3) | Tú làm cho bà từ trước, ở lại cùng người chơi |
| 9 chủ tiệm khác trong chợ | Tiệm bánh, tạp hóa, phở, hoa, sửa xe, sách, may, đồ biển, cá | Thành phần của mạng lưới tiểu thương (mục 10) |

### 2.4 Bốn hồi

| Hồi | Ngày | Tên | Nội dung chính | Mở khóa |
|---|---|---|---|---|
| 1 | 1–7 | Về quê | Đám tang (cảnh mở đầu bằng chữ và tranh tĩnh dựng bằng khối), nhận quán, biết khoản nợ. Học vận hành quán. Thư 1–2. Cuối tuần: họp hội đồng đầu tiên, nghe về dự án resort | Quán, nhập hàng, giá, nhân viên, khảo sát, đếm lưu lượng |
| 2 | 8–14 | Những món nợ của bà | Phát hiện sổ cho vay của bà. Gặp từng tiểu thương. Đối thủ bắt đầu dùng chiêu. The Corner khai trương ngày 10. Thư 3–4 | Quan sát đối thủ, mua báo cáo, kế hoạch tuần đầy đủ, nhiệm vụ phụ |
| 3 | 15–21 | Cơn sóng | Ông Đức đề nghị mua quán (ngày 15). Chính sách mới dồn dập. Nhiệm vụ "Hồi sinh lễ hội biển" bắt đầu. Thư 5–6 | Đàm phán, chi nhánh, đề xuất chính sách ở hội đồng |
| 4 | 22–28 | Quyết định | Lễ hội (ngày 24–26 nếu tổ chức được). Ông Đức đề nghị lần 2 (ngày 25). Ngày 28: hạn trả nợ và phiên bỏ phiếu cuối về dự án resort. Thư 7–8 | Trình bày "Phương án phát triển thị trấn" ở phiên cuối |

Cốt truyện truyền tải chủ yếu bằng: hội thoại khi bấm vào NPC, thư (giao diện tờ giấy), bảng tin, và các "cảnh" ngắn dạng hộp thoại có tranh tĩnh dựng bằng khối 3D (camera đặt sẵn). Không có cảnh cắt hoạt hình phức tạp.

### 2.5 Thư của bà (`data/story/letters.json`)
Mỗi thư 120–200 chữ, giọng ấm, có một bài học kinh doanh lồng vào câu chuyện đời bà.

| Thư | Mở khi | Chủ đề |
|---|---|---|
| 1 | Bắt đầu ngày 1 | Vì sao bà mở quán; lời dặn "biết rõ mình lời bao nhiêu mỗi ly" |
| 2 | Hết ngày 3 | Mùa bà suýt phá sản vì nhập hàng theo cảm tính |
| 3 | Gặp đủ 3 tiểu thương bà từng cho vay | Vì sao bà cho vay không lấy lãi |
| 4 | Đối thủ dùng chiêu lần đầu | Chuyện bà từng bị đối thủ tung tin đồn và cách bà xử lý |
| 5 | Ông Đức đề nghị mua quán | Bà từng từ chối một lời đề nghị tương tự, và nỗi lo của bà |
| 6 | Bắt đầu nhiệm vụ lễ hội | Lễ hội đầu tiên bà tổ chức chỉ có 6 gian hàng |
| 7 | Ngày 22 | "Quán là của cháu. Cháu không nợ bà điều gì." (cho phép người chơi bán quán mà không thấy tội lỗi) |
| 8 | Sau phiên bỏ phiếu cuối | Nội dung khác nhau theo kết thúc |

### 2.6 Nhiệm vụ phụ "Món nợ của bà" (`data/story/quests.json`)
Mỗi nhiệm vụ gắn với 1 khái niệm, phần thưởng là niềm tin, giảm giá nhà cung cấp, hoặc điểm kiến thức.

| # | Người giao | Nhiệm vụ | Khái niệm | Thưởng |
|---|---|---|---|---|
| Q1 | Chú Năm | Tính giá bán nước dừa sao cho chú có lời mà quán vẫn bán được (mini-game nhập giá, game kiểm tra biên lợi nhuận của cả hai bên) | Biên lợi nhuận, chuỗi cung ứng | Nhà cung cấp dừa giảm 10% |
| Q2 | Cô Hạnh | Giúp cô lập kế hoạch trả nợ 8 triệu cho bà trong khả năng của quán cô | Dòng tiền, trả góp | Cô trả 1.000.000đ mỗi 3 ngày nếu quán cô còn mở |
| Q3 | Thầy Minh | Khảo sát 20 học sinh, sinh viên về nhu cầu chỗ học buổi tối | Lấy mẫu | Thầy ủng hộ người chơi ở hội đồng |
| Q4 | Tiệm bánh cô Ba | Tìm nguyên nhân tiệm ế (dùng đếm lưu lượng và quan sát) | Phân tích nguyên nhân | Hợp đồng cung cấp bánh mì giá tốt |
| Q5 | Tuấn | Đề xuất hợp tác: chung chương trình "Thẻ phố" hoặc đường ai nấy đi | Hợp tác cạnh tranh | Mở "Thẻ phố" (mục 10.4) |
| Q6 | Chị Thu (hội đồng) | Ước tính lượng rác nhựa của quán trong 1 tuần | Ước lượng, ngoại ứng | Chị ủng hộ ở hội đồng |
| Q7 | Anh Quang | Lập bảng dòng tiền 7 ngày tới để xin giãn nợ | Dòng tiền, tái cơ cấu nợ | Mở điều kiện tái cơ cấu nợ |
| Q8 | Ông Bảo | Hồi sinh lễ hội biển (nhiệm vụ lớn, mục 10.5) | Hiệu ứng lan tỏa, quản lý dự án | Lễ hội diễn ra ngày 24–26 |

### 2.7 Kết thúc
Xác định tối ngày 28, theo thứ tự ưu tiên từ trên xuống:

| Kết thúc | Điều kiện | Tóm tắt |
|---|---|---|
| E5 Mất quán | Phá sản, hoặc không trả được nợ và không đủ điều kiện tái cơ cấu | Quán bị thu hồi. Người chơi về thành phố. Thư 8 an ủi |
| E4 Bán để cứu | Đã bán quán cho Hải Long | Tùy điều khoản đã đàm phán và Sức sống thị trấn: phần kết tả thị trấn sau 1 năm |
| E1 Gió lại thổi | Giữ quán, xong nợ (trả hết hoặc tái cơ cấu), Sức sống ≥ 65, dự án resort bị bác hoặc được sửa đổi | Kết thúc tốt nhất. Lễ hội năm sau do người chơi tổ chức |
| E2 Thỏa hiệp | Giữ quán, xong nợ, Sức sống ≥ 50, dự án resort thông qua kèm sửa đổi của người chơi | Resort xây nhưng giữ chợ và tuyển dân địa phương |
| E3 Quán còn, phố vắng | Giữ quán, xong nợ, các trường hợp còn lại | Quán sống, thị trấn tiếp tục vắng dần |

Mỗi kết thúc có thêm đoạn phần kết theo `ethicsScore` (mục 12.4) và theo quan hệ với cô Hạnh, Tuấn, chú Năm.

---

## 3. Mục tiêu của người chơi

| Tầng | Mục tiêu | Hiển thị ở đâu |
|---|---|---|
| Cả ván | Giữ quán (xong khoản nợ trước tối ngày 28) và nâng Sức sống thị trấn đủ cao để thay đổi kết quả phiên bỏ phiếu | Thẻ "Mục tiêu" luôn ở góc HUD: nợ còn lại, số ngày còn lại, Sức sống thị trấn |
| Hồi | 1 mục tiêu chính mỗi hồi (gặp các tiểu thương, sống sót qua The Corner khai trương, quyết định lời đề nghị, chuẩn bị phiên cuối) | Sổ nhiệm vụ |
| Tuần | Chỉ tiêu tự đặt trong kế hoạch tuần | Bảng kế hoạch |
| Ngày | Có lãi, khách vui | Báo cáo cuối ngày |

Điểm cuối ván (hiện ở màn kết thúc, không quyết định kết thúc):
`score = cumulativeProfit / 100_000 + townVitality + knowledgePoints × 5 + avgPlanAccuracy × 0.5 + ethicsScore`. Xếp hạng S ≥ 230, A ≥ 170, B ≥ 110, còn lại C.

---

## 4. Thế giới 3D

### 4.1 Bản đồ
- Lưới 32×32 ô, mỗi ô 4m, định nghĩa trong `data/map.json`, dựng lúc chạy bằng code.
- 5 khu, mỗi khu một màu mái nhà chủ đạo:

| Khu | Đặc điểm | Phân khúc chính |
|---|---|---|
| Chợ Cũ (Old Market) | Quán của bà, 9 tiệm tiểu thương, Cà Phê Sóng | Người lao động, gia đình |
| Khu Trường (School Quarter) | Trường cấp 3, cao đẳng, ký túc xá, Trà Sữa Mây | Học sinh, sinh viên |
| Phố Mới (New Street) | Văn phòng, ngân hàng, The Corner (mở ngày 10) | Dân văn phòng |
| Khu Dân Cư (Residential) | Nhà phố, công viên | Gia đình |
| Bến Cảng (Harbor) | Bến thuyền, bãi biển, nhà nghỉ, nơi tổ chức lễ hội | Du khách |

- Công trình đặc biệt: Ủy ban thị trấn (bảng tin, phòng họp), Ngân hàng, Văn phòng Hải Long, Văn phòng tư vấn thị trường, 3 lô trống cho thuê, 2 điểm quan sát mỗi khu.

### 4.2 Dựng hình
- Dùng mesh có sẵn của Godot: `BoxMesh`, `PrismMesh` (mái), `CylinderMesh`, `SphereMesh`, `CapsuleMesh`. Vật liệu `StandardMaterial3D` không texture, màu phẳng, `shading_mode` per-pixel ở mức Cao, per-vertex ở mức Thấp.
- Nhà: hộp + mái lăng trụ + cửa và cửa sổ là hộp mỏng. Kích thước, màu theo seed.
- Cây, đèn, ghế, thuyền: ghép khối, vẽ bằng `MultiMeshInstance3D`.
- Nhân vật: capsule thân + cầu đầu + màu áo theo phân khúc. Người chơi đội mũ.
- Biểu tượng cảm xúc trên đầu NPC: `Sprite3D` billboard, texture vẽ bằng code (hình tròn màu + mặt đơn giản) cho 6 trạng thái. **Không dùng emoji** vì font emoji không ổn định trên web và nặng.
- Mặt nước: `PlaneMesh` màu xanh, sóng bằng shader đơn giản (tắt ở mức Thấp).
- Ngày đêm: đổi màu `ProceduralSkyMaterial` hoặc màu nền và góc `DirectionalLight3D` theo giờ. Đèn đường bật 18:00 (chỉ đổi màu emission, không thêm đèn thật ở mức Thấp).
- Tách code dựng hình vào `scripts/world/builders/` để sau này thay bằng model CC0 dễ dàng.

### 4.3 Hiệu năng
- Renderer: **Compatibility** (bắt buộc để chạy web và điện thoại yếu).
- 3 mức đồ họa: Thấp (không bóng, tối đa 20 NPC hiển thị, tắt sóng nước, scale 3D 0.75), Trung bình (bóng mặt trời đơn giản, 40 NPC), Cao (60 NPC). Lần đầu chạy trên điện thoại hoặc web mặc định Thấp; desktop mặc định Trung bình.
- NPC ở xa hơn 50m chỉ chạy logic, không vẽ. Gộp mesh tĩnh.
- Mục tiêu: ≥ 30 FPS mức Thấp trên điện thoại Android 3GB RAM; dung lượng APK ≤ 60MB; bản web tải ≤ 40MB.

---

## 5. Điều khiển

Tự nhận biết thiết bị cảm ứng (`DisplayServer.is_touchscreen_available()`), có thể đổi trong Cài đặt.

| Hành động | Máy tính | Cảm ứng |
|---|---|---|
| Đi | WASD / mũi tên, hoặc bấm chuột trái lên mặt đất (tự tìm đường) | Joystick ảo nửa trái màn hình, hoặc chạm lên mặt đất |
| Xoay camera | Kéo chuột phải | Kéo 1 ngón ở nửa phải màn hình |
| Zoom | Lăn chuột | Chụm 2 ngón |
| Tương tác | E, hoặc bấm vào NPC/vật | Chạm vào NPC/vật, hoặc nút tròn "Tương tác" góc phải dưới |
| Sổ tay / Bản đồ / Điện thoại / Menu | Tab / M / P / Esc | Các nút biểu tượng ở cạnh trên |

- Tìm đường: `AStarGrid2D` trên lưới bản đồ.
- Va chạm: kiểm tra ô lưới (ô nhà, nước không đi được). Không dùng physics body cho NPC.
- Camera theo sau người chơi, mượt, rút ngắn khi bị nhà che (raycast).
- Nút cảm ứng tối thiểu 48dp, chỉ hiện trên thiết bị cảm ứng.
- Chỉ hỗ trợ màn hình ngang. Kích thước thiết kế 1280×720, stretch mode `canvas_items`, aspect `expand`.

---

## 6. Thời gian
- Ngày chạy 06:00–22:00. Tốc độ x1: 1 giờ game = 10 giây thật. Nút tua x2, x4 và "Bỏ qua tới tối".
- 06:00–08:00 **Chuẩn bị**: đồng hồ dừng tới khi người chơi bấm "Bắt đầu ngày". Nhập hàng, đặt giá, xếp ca tại quầy.
- 08:00–21:00 **Mở cửa**: nhân viên bán, người chơi tự do đi nghiên cứu, gặp NPC, làm nhiệm vụ.
- 22:00 **Báo cáo cuối ngày**, câu hỏi kiến thức, tự lưu.
- Tối Chủ nhật (ngày 7, 14, 21): họp hội đồng (mục 13.2) → tổng kết tuần → kế hoạch tuần mới. Tối ngày 1 có kế hoạch tuần đầu (rút gọn, có hướng dẫn).
- Ngày 28: phiên bỏ phiếu cuối diễn ra 19:00, hạn nợ 21:00, rồi xác định kết thúc.
- Mô phỏng chạy theo bước cố định 1 phút game, tách khỏi tốc độ khung hình. Hộp thoại, sự kiện và bảng giao diện tạm dừng đồng hồ.

---

## 7. Thị trường và phân khúc

### 7.1 Phân khúc (`data/segments.json`)
| Phân khúc | Ngân sách/lần | Độ nhạy giá | Giờ cao điểm | Thích | Quan tâm |
|---|---|---|---|---|---|
| Học sinh – sinh viên | 15–30k | 1.4 | 10–12, 16–19 | trà sữa, trà đào, bánh tráng trộn | giá, món mới |
| Dân văn phòng | 30–60k | 0.8 | 07–09, 12–13 | cà phê, bánh mì, nước ép | nhanh, chất lượng |
| Gia đình | 25–50k | 1.0 | 08–10, 17–20 | nước ép, sinh tố, bánh | sạch, không gian |
| Du khách | 40–90k | 0.6 | 09–17 | nước dừa, cà phê muối, sinh tố | đặc sản, thân thiện môi trường |
| Người lao động | 12–25k | 1.6 | 06–08, 11–13 | cà phê đen, bánh mì | rẻ, no |

### 7.2 Dân số
- Mỗi khu có số người theo phân khúc theo giờ (`data/districts.json`). Giá trị thật ẩn với người chơi.
- Tổng dân số nhân với hệ số `0.7 + 0.6 × townVitality / 100` (thị trấn càng sống, càng nhiều người ra đường). Du khách nhân thêm hệ số lễ hội, chính sách.

### 7.3 Khách chọn quán (logit)
Mỗi giờ, mỗi người có xác suất có nhu cầu `0.08` (× 2 nếu giờ cao điểm). Người có nhu cầu chọn 1 trong các quán trong bán kính 200m hoặc không mua:
```
U(shop) = 1.2 × menuFit + 0.8 × quality + reputation[segment] / 100
        − priceSensitivity × avgPriceOfLikedItems / budgetMid
        − 0.007 × distanceMeters + promoBonus + loyaltyBonus + modifiers
U(none) = 0
P(shop) = exp(U) / (1 + Σ exp(U))
```
Tại quầy: chọn món theo sở thích trong món còn hàng; giá vượt ngân sách × (1 + N(0, 0.1)) thì bỏ đi; chờ quá kiên nhẫn (6–20 phút game) thì bỏ đi tức giận. Ghi lý do mất khách (giá, hết hàng, chờ lâu).

---

## 8. Nghiên cứu thị trường

| Công cụ | Cách làm | Tốn | Kết quả | Dạy |
|---|---|---|---|---|
| Đếm lưu lượng | Tương tác cột "Điểm quan sát" | 1 giờ game | Số người qua theo phân khúc (thật + nhiễu Poisson) | Lấy mẫu theo thời gian |
| Khảo sát | Nói chuyện NPC → "Hỏi khảo sát" | 10 phút game/người; bị từ chối 30% (tăng khi NPC tâm trạng xấu) | Phân khúc, ngân sách, món thích, giá chấp nhận, ý kiến về các quán và về dự án resort; sai lệch ±15% | Cỡ mẫu, sai số, thiên lệch |
| Quan sát đối thủ | Vào quán đối thủ, tương tác quầy | 30 phút game | Menu, giá, hàng chờ, khuyến mãi | Phân tích cạnh tranh |
| Mua báo cáo | Văn phòng tư vấn | 500.000đ/khu | Dân số thật 1 khu (±5%) | Giá trị của thông tin |
| Thử nghiệm giá | Đặt giá khác nhau 2 ngày, bảng so sánh tự động | 0 | Doanh số 2 ngày, ghi chú yếu tố gây nhiễu | A/B test, biến gây nhiễu |
| Đọc đánh giá | Điện thoại trong game | 0 | Đánh giá quán mình và đối thủ (có thể có đánh giá giả) | Độ tin cậy nguồn tin |

**Sổ nghiên cứu** tự tổng hợp: trung bình, khoảng tin cậy `±1.96 × sd/√n`, cảnh báo "Mẫu quá nhỏ" nếu n < 10, cảnh báo "Mẫu có thể lệch" nếu > 70% mẫu từ 1 khu. Biểu đồ lưu lượng theo giờ. Bảng đối thủ có ngày quan sát. Chỉ hiện dữ liệu người chơi đã thu thập.

Dữ liệu nghiên cứu là **bằng chứng** dùng được ở hội đồng (mục 13.2) và khi xin tái cơ cấu nợ.

---

## 9. Kinh tế quán

### 9.1 Ban đầu
Tiền mặt 6.000.000đ. Nợ 20.000.000đ, lãi 0,1%/ngày tính trên dư nợ, đến hạn 21:00 ngày 28. Tiền thuê 0 (quán của bà) nhưng thuế, điện nước vẫn trả. Nhân viên: Tú. Chất lượng 0.4. Danh tiếng mỗi phân khúc 35 (gia đình và người lao động 45 vì tiếng của bà).

### 9.2 Món (`data/products.json`)
| Món | Giá vốn | Giá tham chiếu | Hạn dùng | Có sẵn |
|---|---|---|---|---|
| Cà phê sữa | 8.000 | 20.000 | 5 ngày | ✓ |
| Cà phê đen | 6.000 | 15.000 | 5 ngày | ✓ |
| Bánh mì | 7.000 | 18.000 | hư cuối ngày | ✓ |
| Trà đào | 10.000 | 25.000 | 3 ngày | |
| Trà sữa | 9.000 | 25.000 | 2 ngày | |
| Nước ép cam | 12.000 | 28.000 | 2 ngày | |
| Sinh tố bơ | 15.000 | 35.000 | 1 ngày | |
| Cà phê muối | 11.000 | 32.000 | 5 ngày | |
| Nước dừa | 13.000 | 30.000 | 3 ngày | |
| Bánh tráng trộn | 6.000 | 15.000 | hư cuối ngày | |

Giá bán 5.000–100.000đ, bước 1.000đ. Hàng quá hạn bị hủy cuối ngày, tính vào chi phí.

**Nguồn hàng**: mỗi nguyên liệu có 2 nguồn: "Đại lý thành phố" (rẻ hơn 10%) và "Tiểu thương địa phương" (đắt hơn, nhưng tiền đi vào chợ, giúp tiệm đó sống và tăng niềm tin, mục 10).

### 9.3 Nhân viên (`data/staff.json`)
| Tên | Kỹ năng | Lương/ngày | Tính cách | Ghi chú |
|---|---|---|---|---|
| Tú | 2 | 200.000 | điềm tĩnh | Có sẵn, người địa phương |
| Mai | 4 | 350.000 | nhạy cảm | Người địa phương |
| Hùng | 3 | 250.000 | nóng nảy | Từ thành phố |
| Ngọc | 3 | 280.000 | ổn định | Người địa phương |
| Khang | 2 | 190.000 | vui vẻ | Sinh viên, chỉ ca chiều |
| Lily | 3 | 300.000 | thân thiện | Giỏi tiếng Anh, du khách thích |

- Thời gian phục vụ 1 khách = `6 / (skill × (0.7 + 0.3 × mood/100))` phút game. 2 ca/ngày; làm 2 ca lương ×1.5, tâm trạng giảm.
- Mood < 20 ba ngày liền → nghỉ việc (báo trước 1 ngày).
- Thuê người địa phương tăng chỉ số việc làm địa phương (mục 10.1).

### 9.4 Ngân hàng (anh Quang)
- Vay thêm: gói A lãi đơn 1%/ngày, gói B lãi kép 0,8%/ngày; gói C lãi đơn 0,4%/ngày chỉ khi chính sách hỗ trợ bật và kế hoạch tuần gần nhất có `planQuality ≥ 60`. Hạn mức vay thêm 10.000.000đ.
- **Trả nợ của bà**: trả bất kỳ lúc nào tại ngân hàng.
- **Tái cơ cấu** (mở sau nhiệm vụ Q7): nếu tối ngày 28 trả được ít nhất 60% dư nợ, có bảng dòng tiền 7 ngày (đã nộp trong Q7) và Sức sống ≥ 45, phần còn lại được giãn thêm 60 ngày (tính là "xong nợ" cho kết thúc).
- Màn vay luôn có bảng so sánh tổng phải trả sau 7/14/28 ngày.

### 9.5 Chi phí khác và danh tiếng
- Điện nước 50.000đ/ngày, thuế (mục 13.1), quảng cáo, nâng cấp.
- Danh tiếng theo phân khúc 0–100: khách vui +0.3, khách giận bỏ đi −0.8, tối đa ±8/ngày/phân khúc; sự kiện, chiêu trò cộng trừ trực tiếp.

### 9.6 Lời đề nghị của Hải Long
- Ngày 15: ông Đức đề nghị mua quán 30.000.000đ. Ngày 25: đề nghị lần 2, 35.000.000đ.
- Màn **đàm phán**: người chơi chọn tối đa 2 điều khoản để đòi thêm, mỗi điều khoản làm giá giảm: "Giữ khu chợ trong quy hoạch" (−8tr), "Tuyển 50% lao động địa phương" (−5tr), "Tài trợ lễ hội biển hằng năm" (−3tr), "Giữ tên Quán Gió" (−2tr). Ông Đức chấp nhận nếu tổng giảm ≤ 12tr; nếu người chơi có bằng chứng khảo sát (n ≥ 20) cho thấy dân phản đối resort, ngưỡng tăng lên 15tr.
- Bán quán: nhận tiền, trả nợ tự động, game chuyển sang chế độ "người quan sát" tới ngày 28 (vẫn đi lại, làm nhiệm vụ cộng đồng, dự phiên bỏ phiếu) rồi vào kết thúc E4.

---

## 10. Kinh tế thị trấn và Sức sống

### 10.1 Sức sống thị trấn (Town Vitality, 0–100)
```
townVitality = 0.35 × (openShops / 12 × 100)
             + 0.25 × localJobsIndex
             + 0.20 × touristIndex
             + 0.20 × communityTrust
```
- `openShops`: số trong 12 cửa hàng nhỏ còn mở (9 tiểu thương + 3 quán đối thủ; quán người chơi không tính).
- `localJobsIndex` (0–100): tổng số lao động địa phương có việc trong các cửa hàng so với mức chuẩn.
- `touristIndex` (0–100): du khách mỗi ngày / 200 × 100, tối đa 100.
- `communityTrust` (0–100): trung bình `trust` hướng về người chơi của các NPC có tên.
- Bắt đầu khoảng 30. Cập nhật mỗi tối. Hiển thị trên HUD và biểu đồ theo ngày.

### 10.2 Các cửa hàng nhỏ
- Mỗi tiệm có tiền mặt, chi phí cố định/ngày, doanh thu/ngày = `baseRevenue × (0.6 + townVitality/125) × (1 + localPurchasesFromPlayer / baseRevenue)` × hệ số sự kiện.
- Tiền âm 3 ngày liền → đóng cửa vĩnh viễn (có cảnh thông báo, chủ tiệm nói lời từ biệt). 4 tiệm đã đóng từ trước khi game bắt đầu; ở mức cân bằng mặc định, nếu người chơi không làm gì, 3–4 tiệm nữa sẽ đóng trong 28 ngày.
- Tiệm đóng làm giảm dân số khu Chợ Cũ ra đường (hiệu ứng lan tỏa ngược), quán người chơi cũng mất khách. Đây là cơ chế dạy khái niệm C19.

### 10.3 Người chơi giúp thị trấn bằng cách
- Mua hàng từ tiểu thương địa phương (mục 9.2).
- Thuê người địa phương.
- Làm nhiệm vụ phụ.
- Cho tiểu thương vay (tùy chọn, có rủi ro không đòi được, giống bà).
- "Thẻ phố" (sau Q5): chương trình tích điểm chung giữa các tiệm tham gia; khách quen của tiệm này có `loyaltyBonus` với tiệm khác.
- Đề xuất chính sách ở hội đồng.
- Tổ chức lễ hội biển.

### 10.4 Lễ hội biển (nhiệm vụ Q8)
- Bắt đầu ngày 15. Điều kiện để diễn ra ngày 24–26:
  1. Ít nhất 5 chủ tiệm đồng ý tham gia (mỗi người đồng ý khi `trust ≥ 60` với người chơi).
  2. Gom đủ ngân sách 3.000.000đ (người chơi góp, mỗi tiệm tham gia góp 300.000đ).
  3. Hội đồng cấp phép ở phiên ngày 21 (bỏ phiếu, mục 13.2).
- Khi diễn ra: du khách ×2.5 ở Bến Cảng và Chợ Cũ, các tiệm tham gia doanh thu ×1.8, `communityTrust +10`.
- Không đủ điều kiện: nhiệm vụ thất bại, có cảnh tiếc nuối, thư 6 có đoạn an ủi.

---

## 11. Kế hoạch tuần
Mỗi tối Chủ nhật (và tối ngày 1):
1. **Phân khúc mục tiêu**: 1–2 phân khúc, bên cạnh hiện dữ liệu người chơi đã thu thập.
2. **Hành động** (tối đa 2):

| Hành động | Chi phí | Hiệu quả |
|---|---|---|
| Thêm món | 300.000đ/món | Mở món |
| Nâng cấp nội thất | 2.000.000đ | Chất lượng +0.2 |
| Mở chi nhánh ở lô trống | Cọc 3.000.000đ + thuê theo lô | Quán thứ 2, cần nhân viên riêng (tối đa 2 quán) |
| Tờ rơi nhắm khu | 300.000đ/tuần | +0.4 utility với dân khu đó |
| Mạng xã hội | 500.000đ/tuần | +0.5 utility với sinh viên, du khách |
| Giao hàng qua app | Phí 25%/đơn | +15% nhu cầu từ khách xa > 200m |
| Đào tạo nhân viên | 400.000đ/người | Kỹ năng +1, mood + |
| Ly giấy, ống hút tre | +1.500đ/ly | Du khách +0.3 utility, tránh phạt chính sách nhựa |
| Chuyển sang nguồn hàng địa phương toàn bộ | Giá vốn +8% | Mọi tiệm cung cấp được thêm doanh thu, trust chủ tiệm + |

3. **Chỉ tiêu**: doanh thu tuần, số khách tuần, lợi nhuận tuần, và (từ hồi 2) Sức sống thị trấn cuối tuần. Game gợi ý từ tuần trước, không điền sẵn.
4. **Lý do**: chọn từ danh sách lý do ứng với dữ liệu người chơi thực sự có trong Sổ nghiên cứu.

Chấm điểm:
- `planAccuracy = 100 − mean(|thựcTế − chỉTiêu| / chỉTiêu × 100)`, giới hạn 0–100.
- `planQuality` 0–100: +20 có khảo sát phân khúc mục tiêu n ≥ 10; +20 có quan sát đối thủ trong tuần; +20 hành động khớp sở thích phân khúc mục tiêu; +20 chi phí kế hoạch ≤ 50% tiền mặt; +20 lợi nhuận tuần dương.
- Tổng kết tuần có 2–3 câu nhận xét sinh từ luật.

---

## 12. Đối thủ và chiêu trò

### 12.1 Ba đối thủ
| Quán | Chủ | Khu | Phong cách | Chiêu hay dùng | Câu chuyện |
|---|---|---|---|---|---|
| Cà Phê Sóng | Cô Hạnh | Chợ Cũ | Giá rẻ | Phá giá, khuyến mãi dồn | Nợ bà 8 triệu, nuôi con một mình. Phá giá vì sợ đóng cửa |
| Trà Sữa Mây | Tuấn | Khu Trường | Theo trend | Sao chép món, review giả | Về quê vì thất bại ở thành phố. Có thể thành đối tác (Q5) |
| The Corner | Chị Vy | Phố Mới, mở ngày 10 | Cao cấp, nhiều vốn | Câu kéo nhân viên, giành mặt bằng, tố cáo | Bị công ty mẹ ép chỉ tiêu, có thể nói thật với người chơi nếu trust ≥ 70 |

### 12.2 AI đối thủ
- Chạy cùng mô hình kinh tế (giản lược). Mỗi tối tính `score = personalityWeight × threatLevel × affordability` cho từng chiêu (đủ cooldown 3 ngày), chọn chiêu cao nhất nếu > 0.5.
- `threatLevel` tăng khi người chơi lấy thị phần ở phân khúc của họ.
- Quan hệ ảnh hưởng: nếu `trust` của chủ quán đối thủ với người chơi ≥ 65 thì trọng số chiêu "bẩn" (review giả, tin đồn) giảm 70%. Cô Hạnh ngừng phá giá nếu được giúp trong Q2. Tuấn ngừng sao chép món nếu hợp tác Q5.
- Đối thủ chỉnh giá hằng ngày: mất khách giảm 3–5% (không dưới giá vốn + 15%), đông khách tăng 2–3%.

### 12.3 Chiêu trò
| Chiêu | Tác động | Dấu hiệu | Phản ứng hợp lệ | Khái niệm |
|---|---|---|---|---|
| Phá giá 25% trong 5 ngày | Mất thị phần | Quan sát, khảo sát | Khác biệt hóa, khách quen, giảm giá chọn lọc, nói chuyện trực tiếp với chủ quán | Chiến tranh giá |
| Sao chép món mới | Món giảm sức hút | Menu đối thủ đổi | Cải tiến món, nhắm phân khúc khác | Lợi thế cạnh tranh |
| Review giả chê quán | Danh tiếng sinh viên −6 | Loạt đánh giá 1 sao giống nhau | Trả lời bình tĩnh có bằng chứng, báo cáo nền tảng (50% gỡ), mời khách thật đánh giá | Kiểm chứng thông tin |
| Tin đồn nguyên liệu bẩn | Danh tiếng gia đình −8 | NPC nhắc tin đồn | Kiểm định công khai 400.000đ | Truyền thông |
| Câu kéo nhân viên (+30% lương) | Nhân viên mood < 50 có thể nghỉ | Nhân viên nói chuyện lạ | Tăng lương, ghi nhận, đào tạo | Giữ chân nhân sự |
| Giành lô trống | Lô biến mất | Bảng tin | Hành động sớm, chọn lô khác | Thời điểm |
| Tố cáo lên ủy ban | Kiểm tra trong 2 ngày | Thông báo | Không vi phạm thì không sao | Tuân thủ |
| Mua 1 tặng 1 cuối tuần | Lưu lượng cuối tuần giảm | Bảng tin, quan sát | Sự kiện riêng, nhắm phân khúc khác | Khuyến mãi |

### 12.4 Phản ứng phi đạo đức
- Có thể chọn: thuê review giả chê đối thủ, phá giá dưới giá vốn kéo dài, tung tin đồn.
- Lợi ích: đối thủ mất 10% thị phần 3 ngày. Rủi ro: 40% bị phát hiện → phạt 2.000.000đ, danh tiếng mọi phân khúc −15, `ethicsScore −20`, trust của mọi NPC có tên −15. Không bị phát hiện vẫn `ethicsScore −10`.
- Đẩy một tiệm đối thủ tới đóng cửa làm giảm Sức sống thị trấn; nếu là quán cô Hạnh thì mất khoản trả nợ 8 triệu.
- `ethicsScore` bắt đầu 30, +5 mỗi lần phản ứng hợp lệ trước chiêu của đối thủ.

---

## 13. Chính quyền thị trấn

### 13.1 Chính sách (`data/policies.json`)
Báo trước 3 ngày trên bảng tin, TV trong quán và lời NPC rồi mới có hiệu lực. Mỗi ván 5–6 chính sách (chọn theo seed, mỗi tuần ít nhất 1), cộng thêm chính sách do hội đồng thông qua.

| Chính sách | Tác động | Thích nghi | Khái niệm |
|---|---|---|---|
| Tăng lương tối thiểu 10% | Lương +10% | Tối ưu ca, đào tạo | Chi phí nhân công |
| Thuế: từ khoán 100.000đ/ngày sang 4,5% doanh thu | Quán doanh thu cao đóng nhiều hơn | Tính lại hòa vốn | Thuế |
| Bắt buộc hóa đơn điện tử | Mua máy POS 1.000.000đ trong 5 ngày, không thì phạt 1.500.000đ khi kiểm tra | Mua máy | Tuân thủ |
| Cấm bàn ghế trên vỉa hè | Năng lực −20% trừ khi đã nâng cấp nội thất | Mang đi, giao hàng | Ràng buộc năng lực |
| Hạn chế ly nhựa | Phạt 800.000đ/lần kiểm tra nếu dùng ly nhựa | Ly giấy | Ngoại ứng môi trường |
| Gói hỗ trợ doanh nghiệp nhỏ | Mở vay gói C | Lập kế hoạch tốt | Chính sách hỗ trợ |
| Sửa đường 1 khu 5 ngày | Lưu lượng khu đó −50% | Quảng cáo khu khác | Rủi ro bên ngoài |
| Tăng giá điện 15% | Điện nước +15% | Tính lại chi phí | Chi phí cố định |
| Đợt kiểm tra an toàn thực phẩm | 50% quán bị kiểm tra | Không để hàng quá hạn | Quản lý tồn kho |

Công cụ **"Ước tính tác động"** ở bảng tin: người chơi nhập ước tính thay đổi chi phí/ngày, sai ≤ 20% thì +1 điểm kiến thức.

### 13.2 Họp hội đồng (tối ngày 7, 14, 21 và phiên cuối 19:00 ngày 28)
- Phòng họp trong Ủy ban, camera đặt sẵn, 5 thành viên ngồi bàn.
- Mỗi phiên có 2–3 đề xuất (`data/council.json`): một số do dân, một số do Hải Long vận động, một số do người chơi đề xuất (từ phiên ngày 14, khi `communityTrust ≥ 40`).
- Mỗi thành viên có `stance` ban đầu với từng đề xuất (−50..50) và quan tâm riêng (việc làm, giáo dục, môi trường, ngân sách, phát triển).
- Người chơi được trình bày cho 1 đề xuất mỗi phiên: chọn tối đa 3 "bằng chứng" từ Sổ nghiên cứu. Mỗi bằng chứng hợp lệ (đúng chủ đề, n ≥ 10, không bị cảnh báo lệch) cộng điểm cho thành viên quan tâm chủ đề đó.
```
support(member) = 50 + stance + 0.3 × (trust(member→player) − 50)
                + Σ evidenceBonus(member) + lobbyingModifier
đề xuất thông qua nếu ≥ 3/5 thành viên có support > 50
```
- `evidenceBonus`: +15 nếu bằng chứng khớp mối quan tâm, +5 nếu chỉ liên quan; −10 nếu bằng chứng có cảnh báo "mẫu quá nhỏ" hoặc "mẫu lệch" (thành viên phát hiện, dạy C07, C08).
- Hải Long vận động: mỗi phiên cộng `lobbyingModifier` +10 cho 2 thành viên ngẫu nhiên với các đề xuất của họ.
- Phiên cuối ngày 28: bỏ phiếu "Quy hoạch resort trên khu Chợ Cũ". Người chơi trình bày "Phương án phát triển thị trấn": chọn tối đa 5 bằng chứng và 1 trong 3 phương án (bác bỏ / thông qua kèm sửa đổi: giữ chợ và tuyển địa phương / thông qua nguyên trạng). Sức sống thị trấn cộng `(townVitality − 50) × 0.4` vào support của mọi thành viên (thị trấn đang hồi phục thì ít ai muốn đánh đổi).

---

## 14. Sự cố khác (`data/events.json`)
Từ ngày 3, mỗi ngày 25% có 1 sự cố, không lặp trong 7 ngày, không xảy ra vào ngày có họp hội đồng.

| Sự cố | Lựa chọn | Khái niệm |
|---|---|---|
| Máy pha hỏng | Sửa 600k / Ngừng bán cà phê hôm nay / Mua máy mới 2tr | Chi phí cơ hội |
| Nhà cung cấp tăng giá sữa 30% | Chịu / Tăng giá bán / Đổi nguồn rẻ (30% hàng kém) | Biên lợi nhuận |
| Đoàn 30 khách đặt trước | Nhận / Từ chối | Tồn kho |
| Mưa lớn | Giao hàng tạm / Đóng sớm | Bất định |
| Nhân viên xin tăng lương | Đồng ý / Từ chối / Một nửa | Động lực |
| Nhân viên cãi khách | Bênh nhân viên / Bênh khách / Nói riêng | Quản lý con người |
| Nhân viên ốm | Làm thay (−40% năng lực) / Thuê thời vụ 300k | Dự phòng |
| Người nổi tiếng mạng ghé | Phục vụ đặc biệt / Bình thường | Marketing |
| Một tiểu thương xin vay gấp 1tr | Cho vay / Từ chối / Giới thiệu gói hỗ trợ | Rủi ro tín dụng, cộng đồng |
| Mất điện nửa ngày | Thuê máy phát 400k / Bán đồ không cần điện | Rủi ro vận hành |

---

## 15. NPC có cảm xúc
Lớp độc lập `scripts/sim/ai/emotion_model.gd` (`RefCounted`, không phụ thuộc Node), có test.

### 15.1 Trạng thái
- 5 cảm xúc 0–100: `joy`, `sadness`, `anger`, `fear`, `trust`. Riêng `trust` với người chơi lưu bền theo từng NPC có tên.
- `mood = clamp(50 + (joy + trust − sadness − anger − fear) / 3, 0, 100)`.
- Mỗi phút game: `e += (baseline − e) × 0.05` (riêng `trust` trôi chậm: × 0.005).

### 15.2 Appraisal
Sự việc có `desirability` (−1..1), `caused_by_player` (bool), `unexpectedness` (0..1):
```
intensity = 20 × |desirability| × (1 + unexpectedness) × temperament
desirability > 0: joy += intensity; nếu caused_by_player: trust += intensity × 0.5
desirability < 0 và caused_by_player: anger += intensity; trust −= intensity × 0.5
desirability < 0 và không do người chơi: sadness += intensity × 0.7; fear += intensity × 0.3 × unexpectedness
temperament: điềm tĩnh 0.6, bình thường 1.0, nóng nảy 1.5, nhạy cảm 1.3
```

### 15.3 Ví dụ sự việc
| NPC | Sự việc | desirability | caused_by_player | unexpectedness |
|---|---|---|---|---|
| Khách | Phục vụ nhanh | +0.6 | có | 0.2 |
| Khách | Chờ quá lâu | −0.8 | có | 0.3 |
| Khách | Món muốn bị hết | −0.5 | có | 0.6 |
| Chủ tiệm | Người chơi mua hàng của mình | +0.4 | có | 0.2 |
| Chủ tiệm | Tiệm hàng xóm đóng cửa | −0.6 | không | 0.5 |
| Chủ tiệm đối thủ | Bị người chơi phá giá | −0.6 | có | 0.4 |
| Thành viên hội đồng | Bằng chứng tốt được trình bày | +0.5 | có | 0.3 |
| Nhân viên | Làm 2 ca | −0.4 | có | 0.1 |
| Nhân viên | Tăng lương, đào tạo | +0.8 | có | 0.5 |
| Mọi NPC | Nghe tin đồn xấu về quán | −0.4 | không | 0.6 |

### 15.4 Ảnh hưởng hành vi
- Khách: mood ≥ 65 khi rời → 30% thành khách quen (có tên, tối đa 30), `loyaltyBonus = trust / 250`. Anger ≥ 60 khi rời → danh tiếng −0.5 thêm, 20% để lại đánh giá xấu.
- Khảo sát: `refuseChance = 0.3 + (50 − mood) / 200`.
- Chủ tiệm: `trust ≥ 60` mới tham gia lễ hội, Thẻ phố.
- Đối thủ: xem mục 12.2.
- Hội đồng: `trust` vào công thức support.
- Nhân viên: tốc độ phục vụ, nghỉ việc.
- Biểu tượng trên đầu: vui, buồn, giận, sợ, tin tưởng, trung tính (khi không cảm xúc nào > 55). Tương tác NPC → bảng 5 thanh cảm xúc và câu nói.

### 15.5 Hội thoại
`data/dialogue/*.json`, mỗi câu có trường `vi`, `en`. Chọn theo (NPC hoặc loại NPC, cảm xúc trội, ngữ cảnh: chào / khảo sát / nhiệm vụ / tin đồn / chính sách / đối thủ / resort / sau khi tiệm đóng). Mỗi tổ hợp ≥ 2 câu. NPC có tên có thêm câu theo hồi cốt truyện.

---

## 16. Lớp học tập

### 16.1 Sổ tay của bà (22 khái niệm, `data/concepts.json`)
Mỗi trang viết bằng giọng bà: định nghĩa 2–3 câu, công thức, ví dụ từ đời bà, và ví dụ lấy từ số liệu thật của người chơi lúc mở khóa.

| Mã | Khái niệm | Mở khóa |
|---|---|---|
| C01 | Doanh thu, chi phí, lợi nhuận | Hết ngày 1 |
| C02 | Chi phí cố định, biến đổi | Hết ngày 2 |
| C03 | Biên lợi nhuận | Đổi giá lần đầu |
| C04 | Điểm hòa vốn | Hết ngày 3 |
| C05 | Cung, cầu và giá | Mất ≥ 10 khách do giá trong 1 ngày |
| C06 | Phân khúc khách hàng | Khảo sát ≥ 5 người |
| C07 | Lấy mẫu và sai số | Khảo sát ≥ 10 người |
| C08 | Thiên lệch mẫu | Có cảnh báo mẫu lệch |
| C09 | Thử nghiệm A/B, biến gây nhiễu | Dùng thử nghiệm giá |
| C10 | Thị phần, cạnh tranh | Quan sát đối thủ lần đầu |
| C11 | Khác biệt hóa | Đối thủ sao chép hoặc phá giá |
| C12 | Kế hoạch và chỉ tiêu SMART | Kế hoạch tuần đầu |
| C13 | Tồn kho, hàng hư | Có hàng hư |
| C14 | Lãi đơn, lãi kép | Mở màn ngân hàng |
| C15 | Dòng tiền | Nhận Q2 hoặc Q7 |
| C16 | Chi phí cơ hội | Sự cố máy pha hoặc lời đề nghị mua quán |
| C17 | Thuế và tuân thủ | Chính sách thuế hoặc hóa đơn điện tử |
| C18 | Động lực nhân viên | Nhân viên mood < 35 hoặc bị câu kéo |
| C19 | Hiệu ứng lan tỏa, ngoại ứng | Tiệm đầu tiên đóng cửa, hoặc chính sách nhựa |
| C20 | Bằng chứng và vận động chính sách | Phiên hội đồng đầu tiên người chơi trình bày |
| C21 | Đàm phán | Màn đàm phán với Hải Long |
| C22 | Đạo đức kinh doanh | Gặp chiêu trò đầu tiên |

### 16.2 Câu hỏi cuối ngày
Sinh từ số liệu thật của ngày, trắc nghiệm 4 đáp án, đáp án sai sinh từ lỗi thường gặp. Mẫu: lợi nhuận ngày; số ly hòa vốn; biên lợi nhuận %; nợ sau n ngày lãi kép; khoảng tin cậy từ n, trung bình, độ lệch chuẩn; thuế 4,5% doanh thu; Sức sống thay đổi bao nhiêu nếu 1 tiệm đóng. Đúng +1 điểm kiến thức, sai thì xem lời giải từng bước. Bỏ qua được.

### 16.3 Kiểm tra đầu và cuối (tùy chọn, cho nghiên cứu)
2 bộ đề tương đương A và B, mỗi bộ 10 câu, có VI và EN (`data/pretest.json`). Bộ A trước ngày 1, bộ B ở màn kết thúc. Bỏ qua được.

---

## 17. Ngôn ngữ
- Dùng hệ thống dịch của Godot: `translations/strings.csv` (cột `keys,vi,en`), import thành `.translation`, gọi `tr()`. Dữ liệu nội dung dài (thư, hội thoại, khái niệm, nhiệm vụ) để trong JSON có trường `vi`, `en`, đọc qua một hàm tiện ích theo `TranslationServer.get_locale()`.
- Màn đầu tiên khi mở game lần đầu: chọn "Tiếng Việt" hoặc "English". Đổi trong Cài đặt cập nhật ngay.
- Font: **Be Vietnam Pro** (giấy phép OFL, hỗ trợ đầy đủ dấu tiếng Việt), lưu trong `assets/fonts/`, đặt làm font mặc định của Theme.
- Tiền tệ luôn là đồng: VI `25.000đ`, EN `25,000 VND`.
- Có test: mọi khóa trong `strings.csv` đủ 2 ngôn ngữ, mọi mục nội dung JSON đủ trường `vi` và `en`.

---

## 18. Giao diện
Godot `Control` với Theme chung, tông pastel, chữ ≥ 18px ở 720p, góc bo, bảng bán trong suốt.
- **HUD**: giờ, ngày, thứ, hồi; tiền mặt; nợ còn lại và số ngày còn lại; Sức sống thị trấn; thời tiết; minimap; nút tua; chuông thông báo.
- **Bảng Quầy**: tab Nhập hàng (chọn nguồn đại lý/địa phương) / Giá (hiện biên lợi nhuận ngay) / Nhân viên / Báo cáo nhanh.
- **Điện thoại**: đánh giá online, tin tức, ngân hàng, tin nhắn từ NPC.
- **Sổ tay**: tab Sổ nghiên cứu / Sổ tay của bà / Nhiệm vụ / Thư / Kế hoạch.
- **Bản đồ lớn**: khu, quán, đối thủ, tiểu thương (biểu tượng xám nếu đã đóng), lô trống, điểm quan sát; chạm để tự đi tới.
- **Hộp thoại cốt truyện**: chân dung NPC dựng bằng khối (render một lần ra texture), tên, lời thoại, lựa chọn.
- **Hộp sự kiện / chiêu trò / chính sách / đàm phán**.
- **Phòng họp hội đồng**: danh sách đề xuất, chọn bằng chứng (thẻ kéo hoặc chạm chọn), thanh ủng hộ của từng thành viên cập nhật sau khi trình bày, kết quả bỏ phiếu.
- **Báo cáo cuối ngày**: lãi lỗ, biểu đồ tiền và lợi nhuận, khách theo phân khúc, lý do mất khách, Sức sống thị trấn, câu hỏi.
- **Tổng kết tuần, Kế hoạch tuần**.
- **Màn kết thúc**: cảnh kết, thư 8, phần kết theo đạo đức và quan hệ, điểm, xếp hạng, khái niệm đã học, xuất dữ liệu.
- **Hướng dẫn** ngày 1 lồng vào cốt truyện (Tú hướng dẫn cách vận hành quán), 8 bước, bỏ qua được.
- **Cài đặt**: ngôn ngữ, đồ họa, kiểu điều khiển, tốc độ chữ, seed, mã người chơi.
- Vẽ biểu đồ bằng `Control._draw()` tự viết (đường, cột), không cần thư viện.

---

## 19. Lưu, log, xuất dữ liệu
- Save: `user://save_auto.json` (tự lưu mỗi tối) và `user://save_manual.json`. Trên web Godot tự ánh xạ `user://` vào IndexedDB.
- Log: mỗi bản ghi có `session_id`, `player_code` (tùy chọn), `seed`, `locale`, `platform`, `day`, `game_time`, `type`, `payload`. Loại tối thiểu: `price_set`, `stock_order`, `supplier_choice`, `shift_assign`, `hire`, `fire`, `loan`, `repay`, `restructure`, `research_traffic`, `research_survey`, `research_competitor`, `research_report`, `ab_test`, `weekly_plan`, `weekly_review`, `competitor_tactic`, `tactic_response`, `policy_announced`, `policy_estimate`, `council_presentation`, `council_vote`, `quest_progress`, `offer_received`, `negotiation`, `event_choice`, `quiz_answer`, `pretest_answer`, `posttest_answer`, `day_summary`, `ending`.
- `day_summary`: tiền, doanh thu, lợi nhuận, nợ, khách theo phân khúc, lý do mất khách, danh tiếng, mood nhân viên, Sức sống và 4 thành phần, số tiệm còn mở.
- Xuất: `log_<session>.json`, `day_summary_<session>.csv`, `weekly_<session>.csv`.
  - Web: tải về bằng `JavaScriptBridge.download_buffer()`.
  - Android: ghi vào `OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)`; nếu thất bại, hiện nội dung CSV trong ô văn bản có nút "Sao chép" (`DisplayServer.clipboard_set`).
  - Desktop (khi chạy trong editor): ghi vào `user://exports/` và mở thư mục.
- Không thu thập thông tin cá nhân. Không gửi dữ liệu đi đâu.

---

## 20. Kỹ thuật Godot

- **Engine**: Godot 4.x bản ổn định mới nhất (ghi số phiên bản cụ thể vào `DECISIONS.md`). Bản thường (không phải .NET) vì bản C# không xuất được web.
- **Ngôn ngữ**: GDScript có kiểu tĩnh. Bật cảnh báo kiểu trong Project Settings.
- **Renderer**: Compatibility.
- **Test**: GUT (Godot Unit Test, MIT) trong `addons/gut/`. Chạy không giao diện:
  `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
- **Mô phỏng không giao diện**: `godot --headless --script res://tools/simulate.gd -- --seed 42 --strategy default --days 28`.
- **Kiến trúc**:
  - `scripts/sim/`: toàn bộ logic, lớp `RefCounted` thuần, không gọi Node, không gọi hàm hiển thị. Một lớp `GameState` chứa toàn bộ trạng thái, tuần tự hóa được ra Dictionary/JSON.
  - `scripts/sim/rng.gd`: RNG có seed (dùng `RandomNumberGenerator` với seed cố định; mỗi hệ thống một luồng RNG riêng dẫn xuất từ seed gốc để thứ tự gọi không làm lệch kết quả).
  - Autoload: `Game` (giữ `GameState`, bước mô phỏng, phát signal), `Locale`, `SaveSystem`, `Logger`, `Settings`.
  - `scenes/`: thế giới 3D và UI chỉ đọc trạng thái và gửi lệnh (command) vào `Game`. Không có logic kinh tế trong scene.
- **Dữ liệu**: JSON trong `data/`, nạp một lần lúc khởi động, có hàm kiểm tra schema đơn giản báo lỗi rõ ràng khi thiếu trường.

### 20.1 Cấu trúc thư mục
```
gio-bien/
  project.godot  export_presets.cfg  README.md  DECISIONS.md  CREDITS.md
  addons/gut/
  assets/fonts/BeVietnamPro-*.ttf
  data/
    balance.json map.json districts.json segments.json products.json staff.json
    shops.json competitors.json tactics.json policies.json council.json events.json
    concepts.json pretest.json
    story/ letters.json quests.json acts.json endings.json scenes.json
    dialogue/ named_npcs.json generic.json
  translations/strings.csv
  scripts/
    autoload/ game.gd locale.gd save_system.gd logger.gd settings.gd
    sim/
      game_state.gd rng.gd clock.gd economy.gd inventory.gd staff.gd bank.gd tax.gd
      population.gd choice_model.gd customer_agent.gd
      town.gd shops.gd festival.gd
      competitor_ai.gd tactics.gd policies.gd council.gd events.gd
      research.gd planning.gd negotiation.gd story.gd quests.gd endings.gd scoring.gd
      day_runner.gd
      ai/ emotion_model.gd dialogue_picker.gd
      learning/ concepts.gd quiz_gen.gd tests_prepost.gd
    world/
      world_builder.gd builders/ (house.gd tree.gd props.gd character.gd water.gd)
      player_controller.gd camera_rig.gd npc_layer.gd day_night.gd
      pathfinding.gd interactables.gd emotion_icons.gd
    ui/ hud/ panels/ screens/ widgets/ (chart.gd, virtual_joystick.gd)
  scenes/
    main.tscn world.tscn ui/*.tscn
  tools/ simulate.gd
  tests/ test_*.gd
```

### 20.2 Lưu ý khi tạo file scene bằng văn bản
- Giữ scene `.tscn` đơn giản, phần lớn node tạo bằng code trong `_ready()` để tránh lỗi định dạng file scene.
- Sau khi tạo hoặc sửa scene, chạy `godot --headless --quit` để kiểm tra project mở được không lỗi, và `godot --headless --import` khi thêm tài nguyên mới.

---

## 21. Phát hành (0đ)

| Kênh | Cách | Chi phí |
|---|---|---|
| Web | Xuất HTML5 với **Thread Support tắt** (để chạy được trên host không đặt header COOP/COEP). Đưa lên itch.io (trang HTML) hoặc GitHub Pages | 0đ |
| Android (tải trực tiếp) | Xuất APK release, ký bằng keystore tự tạo, đưa lên itch.io để người chơi tải về cài | 0đ |
| CH Play | Xuất AAB, cần tài khoản Google Play Console (phí 25 USD một lần, xác minh danh tính, tài khoản cá nhân mới phải chạy thử nghiệm kín 12 người trong 14 ngày) | 25 USD một lần, do người dùng tự quyết |

- `export_presets.cfg` có sẵn 3 preset: Web, Android APK, Android AAB.
- Android: target API theo yêu cầu hiện hành của Google Play tại thời điểm build (ghi vào `DECISIONS.md`), min SDK 24, chỉ màn hình ngang, quyền tối thiểu.
- README hướng dẫn: tải export templates, cài JDK và Android SDK (miễn phí), tạo keystore, xuất từng bản, đưa lên itch.io.
- Không có quảng cáo, không mua trong app trong MVP.

---

## 22. Mốc thực hiện và tiêu chí nghiệm thu

### Mốc 0 – Khởi tạo
1. Project Godot mở được bằng `godot --headless --quit` không lỗi.
2. GUT cài trong `addons/gut`, có 1 test mẫu pass khi chạy lệnh ở mục 20.
3. Font, Theme, autoload, cấu trúc thư mục đúng mục 20.1. `CREDITS.md` ghi giấy phép GUT và font.

### Mốc 1 – Lõi mô phỏng (không đồ họa)
1. `tools/simulate.gd` chạy 28 ngày, in bảng theo ngày: tiền, nợ, doanh thu, lợi nhuận, Sức sống, số tiệm mở, chiêu trò, chính sách, kết quả bỏ phiếu, kết thúc đạt được.
2. Có 4 chiến lược: `idle` (không giúp ai, giá tham chiếu), `default` (giá tham chiếu, nhập hàng theo bán hôm trước +10%, phản ứng hợp lệ, mua nguồn địa phương từ tuần 2, làm các nhiệm vụ rẻ), `community` (như default + ưu tiên Sức sống, tổ chức lễ hội), `dirty` (dùng chiêu bẩn). Với 10 seed:
   - `idle`: thường ra E3 hoặc E5, 3–4 tiệm đóng.
   - `default`: không phá sản ở ≥ 8/10 seed, thường ra E2 hoặc E3.
   - `community`: ra E1 ở ≥ 6/10 seed.
   - `dirty`: `ethicsScore` thấp nhất, Sức sống thấp hơn `default`.
   Nếu chưa đạt, chỉnh `balance.json` và ghi lý do vào `DECISIONS.md`.
3. ≥ 50 test pass, bao phủ: lợi nhuận, thuế, lãi đơn/kép, lãi nợ của bà, tái cơ cấu, hàng hư, logit (tổng xác suất = 1, giá tăng thì xác suất giảm), nhiễu khảo sát và khoảng tin cậy, cảnh báo mẫu, công thức Sức sống, tiệm đóng cửa sau 3 ngày âm, điều kiện lễ hội, AI đối thủ (ngưỡng, cooldown, ảnh hưởng của trust), chính sách báo trước 3 ngày, công thức support hội đồng và bằng chứng xấu bị trừ điểm, đàm phán, chấm điểm kế hoạch, appraisal và trôi cảm xúc, xác định kết thúc đúng bảng 2.7, quiz có đúng 1 đáp án đúng, tính tất định theo seed, tiền cuối ngày = đầu ngày + thu − chi, lưu rồi nạp lại `GameState` cho trạng thái giống hệt.

### Mốc 2 – Thế giới 3D và điều khiển
1. Thị trấn dựng từ `map.json` đủ 5 khu và các công trình mục 4.1.
2. Đi bằng bàn phím, chuột, joystick ảo, chạm để tự đi; camera xoay, zoom; không đi xuyên nhà, nước.
3. NPC đi theo dân số khu và giờ; NPC đến quán nào là đúng kết quả mô hình lựa chọn.
4. Ngày đêm, biểu tượng cảm xúc hoạt động.
5. **[NGƯỜI KIỂM TRA]** Cảm giác đi lại, camera, độ dễ nhìn; FPS ở mức Thấp trên web và trên một điện thoại Android thật (ghi số đo vào `DECISIONS.md`).

### Mốc 3 – Lối chơi
1. Mọi bảng mục 18 (trừ cốt truyện) hoạt động với dữ liệu thật từ sim.
2. Đủ công cụ nghiên cứu, kế hoạch tuần, đối thủ, chính sách, sự cố, ngân hàng, nguồn hàng địa phương, Thẻ phố, hội đồng (với đề xuất mẫu).
3. Chơi hết 28 ngày không crash (kiểm tra bằng chế độ tự chơi: `--autoplay` chạy bản có giao diện với chiến lược default ở tốc độ tối đa).
4. **[NGƯỜI KIỂM TRA]** Giao diện đọc được trên màn hình điện thoại 6 inch, nút đủ lớn.

### Mốc 4 – Cốt truyện
1. 4 hồi, 8 thư, 8 nhiệm vụ, 4 phiên hội đồng, 2 lần đề nghị mua quán và đàm phán, lễ hội, 5 kết thúc và phần kết theo đạo đức, quan hệ.
2. Hướng dẫn ngày 1 lồng trong cốt truyện.
3. Có công cụ debug (chỉ trong bản debug): nhảy tới ngày bất kỳ, đặt Sức sống, đặt tiền, ép kết thúc. Dùng nó để kiểm tra cả 5 kết thúc hiển thị đúng.
4. **[NGƯỜI KIỂM TRA]** Đọc thư và hội thoại xem giọng văn có tự nhiên không.

### Mốc 5 – Hoàn thiện và xuất bản
1. Chọn ngôn ngữ lần đầu, đổi trong Cài đặt cập nhật ngay; test đủ khóa VI/EN pass.
2. Save/load đúng ngày, giờ, vị trí, mọi hệ thống, trên cả web và Android.
3. Xuất 3 file dữ liệu trên web và Android (hoặc phương án sao chép).
4. Kiểm tra đầu, cuối ván hoạt động.
5. Xuất được bản Web (chạy được qua server tĩnh cục bộ) và APK. Ghi dung lượng từng bản.
6. `README.md` song ngữ: cài, chạy, chơi, sửa nội dung JSON, chỉnh cân bằng, xuất bản web/APK, đưa lên itch.io, ghi chú về CH Play.
7. Rà lại tất cả tiêu chí mốc 0–5, báo cáo đạt/chưa đạt và danh sách việc [NGƯỜI KIỂM TRA] còn lại.

---

## 23. Ngoài phạm vi MVP
Âm thanh và nhạc, lồng tiếng, hoạt hình nhân vật phức tạp (chỉ có lắc lư khi đi), nhiều hơn 2 quán, nhiều thị trấn, chơi mạng, tài khoản, NPC dùng LLM, model 3D tải ngoài, trang trí nội thất tự do, iOS, màn hình dọc, quảng cáo, mua trong app, ngôn ngữ thứ ba.

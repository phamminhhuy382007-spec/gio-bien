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
- Mốc 2: xong phần code (2026-12-13), chờ người kiểm tra (FPS web/Android, cảm giác điều khiển).
  - 96 test pass (12 test mới trong `tests/test_world.gd`).
  - Máy HUY (RX 7600, desktop): mức Thấp, x4, tự chơi 75 giây không lỗi, khoảng 200 FPS. Chưa đo trên web và điện thoại thật.
  - Đổi phong cách đồ họa theo yêu cầu của người dùng (2026-12-13): cảnh vật kiểu khối vuông có hiệu ứng ánh sáng, nhân vật chibi tròn. Người dùng cũng yêu cầu tự làm tiếp các mốc, không dừng chờ duyệt từng mốc, gom việc [NGƯỜI KIỂM TRA] báo một lần.
  - Sau khi đổi: mức Thấp 54 draw call, khoảng 72 nghìn tam giác mỗi khung; mức Cao 353 draw call, khoảng 344 nghìn (gồm bóng đổ). Dựng thị trấn mất khoảng 0,9 giây trên máy HUY. Bản web (không luồng) 33 MB, chạy được trong trình duyệt.

- Mốc 3: xong phần code (2026-12-13). 108 test pass. Tự chơi 28 ngày qua giao diện (seed 42, mặc định, x4, headless): tới ngày 28 không lỗi script, kết thúc E3, hạng S, 4 kế hoạch tuần, 18 khái niệm. Thêm vào nhà có nội thất và đồ họa mềm hơn theo yêu cầu. Chờ người kiểm tra giao diện trên điện thoại 6 inch.
- Mốc 4: xong (2026-12-14). 115 test pass. Thư, cảnh, 5 kết thúc, phần kết, hội thoại NPC, hướng dẫn ngày 1, công cụ debug F9. Chờ người kiểm tra đọc giọng văn thư và hội thoại.
- Mốc 5: xong phần code (2026-12-14). 119 test pass. Web 32 MB (chạy được qua server tĩnh, đã thử chọn ngôn ngữ, đặt tên, bắt đầu ngày, tải lại trang thì chơi tiếp đúng giờ), APK debug 27 MB (arm64-v8a, API 24–36). Chưa thử APK trên điện thoại thật.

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

## Quyết định Mốc 2
- Bản đồ sinh bằng `tools/gen_map.py` ra `data/map.json` (32×32 ô, 4 m). Ký hiệu: `.` cỏ, `=` đường, `p` quảng trường, `,` cát, `D` cầu tàu, `L` lô trống, `B` nhà, `T` cây, `W` nước. Đường ngang ở hàng 10, 16, 23; đường dọc ở cột 7, 15, 24. Quán của bà ở ô (16,17), người chơi xuất hiện ở (17,20).
- Giờ mở cửa được mô phỏng một lần lúc 08:00 (như sim Mốc 1). Đám đông 3D phát lại kết quả đó theo giờ: `today.visits[giờ][khu][phân khúc][quán]`. Vì vậy đổi giá trong ngày chỉ có tác dụng từ ngày hôm sau (Mốc 3 sẽ xem lại nếu cần).
- NPC đi tới quán là bản thu nhỏ của kết quả mô hình lựa chọn: mỗi giờ tối đa 16 người, chia theo phương pháp phần dư lớn nhất nên tỷ lệ giữa các quán giữ đúng (sai tối đa 1 người mỗi ô). Người đi dạo: 12 người/giờ, chia theo dân số khu × phân khúc, giờ cao điểm của phân khúc tính đủ, ngoài cao điểm ×0,35. Đường đi dài quá 30 ô thì cắt bớt đoạn đầu (coi như người đó đi từ xa tới).
- Tốc độ đi của NPC nhân theo tốc độ đồng hồ (x2, x4). Khi mở bảng (đồng hồ dừng) NPC đứng yên. Lúc chuẩn bị (06:00, đồng hồ chưa chạy) chỉ có NPC có tên đứng ở chỗ của mình.
- Khách rời quán người chơi hiện biểu tượng cảm xúc theo kết quả trong ngày (tỷ lệ khách bị mất vì chờ, hết hàng, giá).
- NPC có tên đứng ở chỗ riêng (`npc_spots`), biểu tượng lấy từ `EmotionModel.dominant()`. Bấm E hoặc chạm vào NPC mở bảng 5 thanh cảm xúc và một câu chào tạm (hội thoại đầy đủ ở Mốc 4). Bảng mở thì đồng hồ dừng.
- Tương tác với công trình (ngân hàng, ủy ban, quán đối thủ, bảng tin, điểm quan sát) ở Mốc 2 chỉ báo "có ở bản sau"; Mốc 3 nối vào bảng thật.
- Camera: mặc định nhìn từ phía đông (yaw 90°), cao 48°, cách 18 m, zoom 6–40 m. Kiểm tra bị nhà che bằng cách bước 0,5 m dọc tia và so với chiều cao nhà trên lưới (không dùng physics).
- Va chạm người chơi: kiểm tra 5 điểm (tâm và 4 phía, bán kính 0,35 m) trên lưới, trượt theo từng trục. Bấm chuột hoặc chạm lên mặt đất: tìm đường A* rồi đi tới đúng điểm bấm.
- Cảm ứng: chạm ở 40% bên trái là joystick, chỗ khác kéo để xoay camera, 2 ngón để zoom, chạm nhanh để đi tới. Sự kiện chuột giả lập từ cảm ứng bị bỏ qua để không xử lý hai lần.
- Đèn đường: mọi bóng đèn chung một MultiMesh, bật bằng emission lúc 18:00.
- HUD tạm (`scripts/ui/hud/hud.gd`) dựng bằng code; bảng đầy đủ làm ở Mốc 3.
- Lệnh chụp màn hình kiểm tra: `godot_console.exe --path . -- --seed 42 --level 1 --minute 180 --shot <file.png>` (thêm `--days N`, `--npc ID`, `--cell X,Y`, `--yaw/--pitch/--dist`, `--gfx`). Chạy thử: `-- --autoplay --speed 4 --quit-after 60`.

## Đồ họa kiểu khối (thay cho dựng hình Mốc 2 ban đầu)
- Người dùng muốn "giống kiểu Minecraft có shader" nhưng nhân vật "kiểu chibi", không vuông. Làm phong cách khối riêng của game: không dùng texture, mô hình hay tên của game khác.
- Cảnh vật: lưới khối 1 m (`scripts/world/voxel/`). 1 ô bản đồ = 4×4 khối, mặt đất là khối ở y = -1 nên người đi ở y = 0. Mỗi tầng nhà cao 4 khối (trước là 3 m), nhà lùi vào 1 khối mỗi phía trong ô của nó. Mái bậc thang tối đa 4 lớp; văn phòng, ngân hàng, trường có mái bằng, lan can và bồn nước.
- Bộ dựng mesh chỉ vẽ mặt khối giáp không khí, mỗi đỉnh tối đi theo 3 khối kề (che khuất góc), mỗi khối lệch màu nhẹ theo hash. Chia mesh theo vùng 32×32 khối. Cửa sổ và đèn nằm ở surface riêng có emission, bật lúc 18:00.
- Cây, dừa là khối, chỉ đặt trên ô `T` (ô không đi được). Hoa, xe máy, sạp chợ, dù bãi biển, đèn đường là hộp nhỏ trong MultiMesh. Xe máy và sạp đứng trên ô đi được nhưng người chơi đi xuyên qua được (đồ trang trí, không chặn đường).
- Hiệu ứng mức Trung bình/Cao: bóng mặt trời, sương theo khoảng cách, glow, tonemap ACES, nắng chiều vàng lúc 17–18h, mây khối trôi, nước có shader (gợn sóng bằng normal, phản chiếu bầu trời theo Fresnel, lấp lánh nắng, trong suốt gần bờ). Mức Cao thêm sóng dịch đỉnh. Mức Thấp: không bóng, không sương, glow, mây, hoa; nước màu phẳng; chân tay nhân vật gộp vào thân (1 draw call mỗi người).
- Nhân vật chibi: đầu tròn to, tóc, mắt, má hồng, thân và tay chân tròn. Người chơi đội mũ tai bèo trắng, một số người lao động và tiểu thương đội nón lá. Phần đứng yên gộp thành một mesh có màu theo đỉnh, lưu cache theo kiểu dáng. Tay chân vung khi đi (mức Trung bình/Cao).
- Camera: khi bị nhà che thì nâng góc nhìn trước (tối đa 82°), chỉ kéo gần khi vẫn bị che; kiểm tra thêm 4 điểm cách 0,7 m để không cắt vào tường.
- Lớp joystick đổi tên thành `TouchJoystick` vì Godot 4.8 đã có lớp dựng sẵn `VirtualJoystick`.
- Export templates Godot 4.8 cài ở `C:\Tools\Godot\editor_data\export_templates\4.8.stable`. Godot chạy ở chế độ tự chứa (file `C:\Tools\Godot\._sc_`), nên cài đặt editor và dữ liệu `user://` khi chạy từ editor nằm trong `C:\Tools\Godot\editor_data`, không ở AppData.
- Bản web: preset "Web" trong `export_presets.cfg`, không dùng luồng (chạy được trên hosting thường như GitHub Pages), xuất ra `build/web/` (không commit).

## Quyết định Mốc 3
- Quyết định của người chơi không chờ bằng `await` trong sim (Godot 4 không cho gọi coroutine mà không await). Chiến lược trả `DayRunner.ASK` / `ASK_INT` / `{"ask": true}`, câu hỏi nằm trong `state.pending` (được lưu cùng bản save) và giao diện trả lời qua `resolve_event`, `resolve_tactic`, `resolve_offer`, `resolve_quiz`, `resolve_plan`. Câu hỏi bỏ ngỏ tới cuối ngày: sự cố tính là "không làm gì", chiêu đối thủ là "không làm gì", loại khác bị bỏ.
- `PlayerStrategy` hỏi mọi thứ. Khi bật `--autoplay`, các cửa sổ hỏi vẫn mở và tự trả lời bằng chiến lược tự chơi (đóng sau 0,15 giây), nên tự chơi đi qua đúng đường của người chơi thật.
- Hội đồng họp lúc 19:00 ngày họp (và ngày 28 cho phiên cuối): đồng hồ dừng, mở cửa sổ hội đồng; trình bày xong thì sim không họp lại lúc cuối ngày (`today.council_done`, `today.final_done`).
- Đồng hồ dừng khi có cửa sổ mở. Việc nghiên cứu tốn giờ chơi: khảo sát 10 phút mỗi người, quan sát đối thủ 30 phút, đếm lưu lượng 60 phút. Mỗi tiệm chỉ ghé hỏi thăm được 1 lần mỗi ngày.
- Thời tiết trên HUD: mưa khi có sự cố mưa lớn, ngày khác xoay vòng nắng / nhiều mây / gió nhẹ theo seed (chỉ để hiển thị, không ảnh hưởng sim).
- Giao diện dựng bằng code (`scripts/ui/`): lớp `UI` (màu, nút cao 52 px, bảng, thẻ), `UiWindow` (cửa sổ có tab, cuộn), `Chart` (đường, cột), `TownMapView` (minimap và bản đồ lớn), `UiRoot` (thứ tự câu hỏi: quiz, kế hoạch, chiêu đối thủ, sự cố, lời đề nghị; thông báo chuông; phím tắt Tab, M, P, C, Esc).
- Tham số dòng lệnh thêm: `--autoplay [chiến lược]`, `--quit-on-end`, `--open WHICH` (mở sẵn một bảng để chụp ảnh).

## Vào trong nhà (yêu cầu của người dùng, Mốc 3)
- Mọi tòa nhà đều vào được. Đứng ở cửa bấm E (hoặc nút tương tác) để vào; đi ra cửa thì về đúng chỗ cửa ngoài thị trấn, camera trở lại góc cũ.
- Phòng là một "bản đồ" riêng (`scripts/world/interior.gd`): chỉ dựng khi bước vào và xóa khi ra. Thị trấn được ẩn (giữ trong bộ nhớ, không dựng lại), đám đông ẩn và dừng xử lý, minimap ẩn. Nhờ vậy thị trấn không phải chứa đồ nội thất.
- Phòng dùng khối 0,5 m (mịn hơn khối 1 m ngoài phố) và lưới đi 1 m là một `TownMap` nhỏ, nên đi phím, chạm để đi và A* dùng lại nguyên bộ cũ. Kích thước phòng theo diện tích nhà (4 m mỗi ô), giới hạn 14 × 11 m.
- Cửa luôn ở tường trước, phía camera; tường trước chỉ cao 0,5 m để nhìn vào phòng từ trên. Xung quanh phòng là nền tối, có một đèn ấm trong phòng.
- Nội thất theo loại nhà: quán cà phê (quầy, máy pha, kệ, bảng menu, bàn ghế; quán của bà có ảnh bà), tiệm tạp hóa (kệ hàng, thùng hàng, quầy cân), ngân hàng / văn phòng (quầy giao dịch, tủ, ghế chờ), ủy ban (bàn họp dài, băng rôn), trường (bảng, bàn học), nhà dân (giường, tủ, bàn thờ, bếp, tủ lạnh, sofa), nhà nghỉ, kho thuyền.
- Nhà có chủ (quán, tiệm, ngân hàng, Hải Long, văn phòng tư vấn, ủy ban) có người đứng sau quầy; đứng trước quầy bấm E mở đúng bảng của nơi đó như trước. Nhà dân không có bảng.

## Đồ họa mềm hơn (yêu cầu của người dùng, Mốc 3)
- Người dùng thấy "đồ họa bị pixel quá", muốn "mềm mại hơn như có cỏ". Giữ nhà khối, nhưng: bỏ ô cỏ hai màu lốm đốm và giảm độ lệch màu từng khối trên mặt đất, đường, vỉa hè, lá cây; khử răng cưa MSAA (Thấp 2x trên PC, tắt trên web/điện thoại; Trung bình 2x; Cao 4x); mức Thấp chỉ giảm độ phân giải 3D trên web/điện thoại.
- Cỏ: búi cỏ 5 lá thuôn (MultiMesh, 1 draw call) trên khối cỏ, lay theo gió bằng shader ở mức Trung bình/Cao; mức Thấp ít cỏ, đứng yên. Bụi cây tròn (MultiMesh) từ mức Trung bình.
- Chế độ tự chơi chỉ tự đóng bảng câu hỏi/báo cáo/hội đồng; bảng người chơi tự mở (E, nút, phím tắt) thì giữ nguyên. (Lỗi người dùng gặp: bấm E bảng bật ra rồi đóng ngay, vì lúc đó cửa sổ tự chơi thử đang chạy.) Các lần chạy thử dài chạy `--headless` để không bật cửa sổ lên màn hình người dùng.

## Quyết định Mốc 4 (cốt truyện)
- Nội dung truyện nằm trong dữ liệu, không trong code: `data/story/letters.json` (thư 1–7, thư 8 năm bản E1–E5), `data/story/scenes.json` (cảnh mở đầu, đầu hồi 2/3/4 vào ngày 8/15/22, cảnh lời đề nghị, lễ hội, 5 cảnh kết thúc, phần kết, 6 bước hướng dẫn), `data/dialogue/lines.json` (câu mở theo 6 cảm xúc, thân câu theo loại NPC × ngữ cảnh, câu riêng của 12 NPC có tên theo từng hồi). `Story` (scripts/story/story.gd) chọn và ghép.
- Cảnh là ảnh tĩnh dựng bằng chính thị trấn: mỗi khung đặt camera (ô, góc, khoảng cách, giờ trong ngày) hoặc vào một tòa nhà, hộp chữ dưới màn hình gõ dần theo tốc độ chữ trong Cài đặt; bấm lần đầu hiện hết chữ, lần hai sang khung. Xong cảnh thì trả nhân vật và camera về chỗ cũ.
- Thứ tự mở: màn hình đặt tên → cảnh tới hạn → thư chưa đọc → các câu hỏi. Cảnh lời đề nghị chạy trước bảng thương lượng.
- Tên người chơi và màu áo (4 màu) lưu trong `flags`; tên chèn vào thư và cảnh qua `{name}`. Bỏ trống thì tên là "An".
- Hướng dẫn ngày 1: thẻ nhỏ của Tú ở dưới màn hình, 8 bước như GDD 18 (quầy, nhập hàng, mở quán, nói chuyện, bản đồ, khảo sát, sổ tay, báo cáo), bước nào làm rồi thì tự qua, làm theo thứ tự nào cũng được, có nút bỏ qua. Không khóa lối chơi.
- Phần kết 4 câu: đạo đức (≥50 cao, <20 thấp), cô Hạnh, Tuấn, chú Năm (theo tiệm đóng/còn, cờ hợp tác và độ tin ≥60/55).
- Công cụ debug (F9, chỉ bản debug): nhảy tới ngày (chạy các ngày bằng chiến lược mặc định), đặt Sức sống, đặt tiền, ép kết thúc E1–E5 (đặt trạng thái cần cho kết thúc đó rồi chốt), mở thư hay cảnh bất kỳ. Dùng để chụp đủ 5 kết thúc.
- Chụp ảnh/chạy thử (`--shot`, `--days`) bỏ qua cốt truyện trừ khi thêm `--story`.

## Góc nhìn thứ nhất (yêu cầu của người dùng, sau Mốc 4)
- Mặc định là góc nhìn thứ nhất: mắt ở độ cao đầu nhân vật chibi (1,05 m), thân nhân vật ẩn. Phím V hoặc nút "Góc nhìn" đổi qua lại với góc nhìn từ sau lưng; lăn chuột ra từ góc thứ nhất cũng chuyển sang góc sau lưng, lăn vào hết cỡ thì về lại. Lựa chọn lưu trong Cài đặt.
- Trên máy tính: con trỏ ẩn, di chuột để nhìn (ngẩng/cúi tối đa 70°), WASD đi theo hướng nhìn, E hoặc bấm chuột trái để tương tác với thứ ở gần (bấm chuột vào chỗ trống thì đi tới điểm ở giữa màn hình). Giữ Alt hoặc mở bảng (Esc, Tab, M, C, P) thì con trỏ hiện lại. Có chấm ngắm ở giữa màn hình.
- Trên điện thoại: nửa trái là cần điều khiển, kéo nửa phải để nhìn, chạm để đi tới / nói chuyện như cũ.
- Cảnh truyện vẫn dựng từ góc nhìn bên ngoài rồi trả về góc người chơi đang dùng.

## Quyết định Mốc 5
- Lần đầu mở game hỏi ngôn ngữ (Tiếng Việt / English), lưu trong `settings.cfg`.
- Lưu: tự lưu mỗi tối; trên web và điện thoại thêm tự lưu mỗi giờ trong game (phút :30) và khi tab bị ẩn/rời trang (`visibilitychange`, `pagehide`) hoặc app tạm dừng. Bản lưu giữ cả giờ trong ngày, vị trí, hướng nhìn và tòa nhà đang đứng trong; `flags.begun_day` cho biết ngày đã bắt đầu để khi tải không chạy lại phần đầu ngày.
- Mở game khi có bản lưu (chưa kết thúc): tải bản lưu và hỏi "Chơi tiếp / Chơi ván mới".
- Các lần chạy kiểm tra (`--shot`, `--autoplay`, `--days`, `--seed`, GUT) không ghi đè bản lưu của người chơi (`Game.saves_enabled = false`).
- Xuất dữ liệu: dựng lại nhật ký từ `state.log` (còn sau khi tải lại) thay vì bộ nhớ của GameLog. Cột CSV tổng kết ngày lấy theo khóa có trong dữ liệu (phân khúc, lý do mất khách, thành phần Sức sống).
- Android: preset APK không dùng Gradle (chỉ arm64-v8a, ký bằng keystore debug); preset AAB dùng Gradle, chưa xuất (cần Android Build Template). JDK 17 Temurin và Android SDK (build-tools 36.1.0, platform 36) cài ở `C:\Tools`, đường dẫn đặt trong `C:\Tools\Godot\editor_data\editor_settings-4.8.tres` (Godot chạy chế độ tự chứa).
- Biểu tượng game `icon.svg` vẽ tay bằng SVG.
- Phát hành công khai (người dùng đồng ý 2026-12-13): release v0.1.0 trên GitHub kèm APK bản release (ký bằng keystore debug, không có công cụ debug F9), bản web ở nhánh `gh-pages` qua GitHub Pages: https://phamminhhuy382007-spec.github.io/gio-bien/

## Nhà chi tiết hơn (yêu cầu của người dùng, theo ảnh mẫu)
- Mái dốc thật (33°) thay cho mái bậc thang bằng khối: hai tấm mái có hàng ngói cong vẽ bằng shader, nóc mái, diềm mái trắng, đầu hồi cùng màu tường. Có ở mọi mức đồ họa.
- Tường gạch cho khoảng một nửa nhà dân (gạch và mạch vữa vẽ bằng shader theo vị trí thế giới, đánh dấu bằng alpha của màu đỉnh); mức Thấp không vẽ gạch.
- Chi tiết nhỏ hơn 1 khối (MultiMesh hộp, vài draw call): khung và song cửa sổ, bậu cửa, cửa chớp gỗ có nan, gờ mái và chân tường, ống thoát nước, máy lạnh, khung cửa, bậc thềm, đèn tường, chậu cây, lan can ban công, mái hiên nhỏ trên cửa nhà dân, ống khói, cửa sổ tròn đầu hồi, đèn lồng đỏ ở chợ cũ, tên quán và tòa nhà (Label3D). Mức Thấp bỏ các chi tiết này.
- Mái khu dân cư đổi từ xanh lá sang đỏ ngói cho giống phố biển.

## Lỗi kỹ thuật đã gặp
- Renderer Compatibility (Godot 4.8): bật bóng mặt trời thì mặt được chiếu sáng bị cháy trắng (sáng gấp khoảng 10 lần). Cách xử lý: khi bật bóng, nhân năng lượng mặt trời với 0,11 (`DayNight.SHADOW_SUN_K`). Nếu bản Godot sau sửa lỗi này thì bỏ hệ số.
- Control con trực tiếp của CanvasLayer đôi khi không tự giãn theo anchors (kích thước 0), nên HUD tự đặt kích thước bằng khung nhìn mỗi khung hình.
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

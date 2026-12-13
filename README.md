# Gió Biển: Quán Của Bà · Breezy Bay: Grandma's Shop

[Tiếng Việt](#tiếng-việt) · [English](#english)

**Chơi ngay / Play now**: https://phamminhhuy382007-spec.github.io/gio-bien/ · **APK (Android)**: https://github.com/phamminhhuy382007-spec/gio-bien/releases/latest

---

## Tiếng Việt

Game mô phỏng kinh doanh 3D có cốt truyện, dùng để học kinh tế. Bạn là sinh viên kinh tế năm cuối, về thị trấn biển Gió Biển sau khi bà mất, và có 28 ngày để trả món nợ 20 triệu của quán nước. Làm bằng Godot 4.8 (bản thường, không phải .NET), chạy trên máy tính, trình duyệt web và Android.

- Đặc tả đầy đủ: `GDD.md`. Các quyết định và tiến độ: `DECISIONS.md`. Giấy phép tài nguyên: `CREDITS.md`.

### Cài và chạy
1. Tải Godot 4.8 bản thường cho Windows từ godotengine.org, giải nén (ví dụ vào `C:\Tools\Godot`).
2. Mở Godot, chọn Import, chọn file `project.godot` trong thư mục này, rồi bấm Chạy (F5).
3. Lần đầu mở game sẽ hỏi ngôn ngữ (đổi lại được trong Cài đặt).

Chạy test (GUT):
```
C:\Tools\Godot\godot_console.exe --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
```
Mô phỏng nhanh không có đồ họa (chiến lược `idle`, `default`, `community`, `dirty`):
```
C:\Tools\Godot\godot_console.exe --headless --script res://tools/simulate.gd -- --seed 42 --strategy default --days 28
```

### Cách chơi
- **Di chuyển**: WASD hoặc phím mũi tên. Mặc định là góc nhìn thứ nhất: di chuột để nhìn quanh. Phím **V** (hoặc nút "Góc nhìn") đổi sang góc nhìn sau lưng; lăn chuột để thu phóng.
- **Tương tác**: đứng gần người hoặc cửa rồi bấm **E** (hoặc bấm chuột trái). Vào nhà để xem bên trong.
- **Con trỏ chuột**: giữ **Alt** để bấm các nút trên màn hình. Esc mở Cài đặt.
- **Phím tắt**: C quầy, Tab sổ tay, M bản đồ, P điện thoại.
- **Điện thoại / máy tính bảng**: nửa trái màn hình là cần điều khiển, kéo nửa phải để nhìn, chạm vào người để đi tới và nói chuyện.
- **Một ngày**: sáng chuẩn bị (nhập hàng, đặt giá, xếp ca), bấm "Bắt đầu ngày", quán mở từ 8:00 tới 21:00, tối xem báo cáo. 1 giờ trong game bằng 10 giây ở tốc độ x1.
- **Mục tiêu**: trả nợ trước ngày 28, giữ cho thị trấn sống (Sức sống), và quyết định chuyện dự án resort của Hải Long. Có 5 kết thúc.
- Game tự lưu mỗi tối và định kỳ trong ngày. Mở lại sẽ hỏi chơi tiếp hay chơi ván mới. Lưu và tải thủ công trong Cài đặt.
- **Xuất dữ liệu** (cho nghiên cứu): Cài đặt hoặc màn kết thúc → "Xuất dữ liệu" tạo 3 file: `log_<phiên>.json`, `day_summary_<phiên>.csv`, `weekly_<phiên>.csv`. Trên web file được tải về; trên Android ghi vào thư mục Download (không ghi được thì hiện nội dung để sao chép); trên máy tính ghi vào `user://exports` và mở thư mục đó.

### Sửa nội dung (JSON)
Toàn bộ nội dung nằm trong `data/`, không cần sửa code. Mọi chữ đều có cả `vi` và `en`.

| File | Nội dung |
|---|---|
| `data/balance.json` | Số liệu cân bằng: tiền và nợ ban đầu, giờ mở cửa, giá, chi phí, ngưỡng kết thúc, điểm |
| `data/products.json` | Món bán, giá vốn, giá gợi ý |
| `data/segments.json` | 5 nhóm khách và độ nhạy giá, chất lượng, hàng đợi |
| `data/shops.json`, `data/competitors.json` | Tiệm trong chợ và 3 đối thủ |
| `data/npcs.json`, `data/staff.json` | Dân phố có tên, nhân viên |
| `data/events.json`, `data/tactics.json`, `data/policies.json`, `data/council.json` | Sự kiện, chiêu trò đối thủ, chính sách, đề xuất hội đồng |
| `data/concepts.json` | 22 khái niệm kinh tế và câu hỏi |
| `data/map.json`, `data/districts.json` | Bản đồ ô, tòa nhà, khu |
| `data/story/*.json` | Hồi, nhiệm vụ, kết thúc, thư của bà (`letters.json`), các cảnh (`scenes.json`, gồm cả hướng dẫn ngày 1) |
| `data/dialogue/lines.json` | Câu thoại NPC theo cảm xúc, loại người, ngữ cảnh và hồi |
| `translations/strings.csv` | Chữ giao diện (cột `vi`, `en`) |

Sau khi sửa `translations/strings.csv`, mở Godot một lần (hoặc chạy `godot_console.exe --headless --import`) để cập nhật bản dịch. Chạy lại test để chắc mỗi khóa có đủ hai ngôn ngữ.

### Chỉnh cân bằng
1. Sửa số trong `data/balance.json`.
2. Chạy mô phỏng với 4 chiến lược, tối đa 10 seed một lần, ví dụ:
   ```
   C:\Tools\Godot\godot_console.exe --headless --script res://tools/simulate.gd -- --seed 1 --strategy idle --days 28
   ```
3. Mục tiêu đang giữ: `idle` thường phá sản (E5), `default` sống sót (E2/E3), `community` đạt E1, `dirty` có điểm đạo đức thấp nhất. Kết quả hiện tại ghi trong `DECISIONS.md`.
4. Chạy lại toàn bộ test.

### Xuất bản bản Web
1. Cài export templates của Godot 4.8 (Editor → Manage Export Templates → Download).
2. Project → Export → chọn preset **Web** → Export Project → `build/web/index.html`. Hoặc dòng lệnh:
   ```
   C:\Tools\Godot\godot_console.exe --headless --export-release "Web" build/web/index.html
   ```
3. Chạy thử bằng server tĩnh cục bộ (không mở thẳng file):
   ```
   cd build/web
   python -m http.server 8000
   ```
   rồi mở `http://localhost:8000`.
4. Dung lượng hiện tại: khoảng **32 MB** (index.wasm 31 MB, index.pck 0,8 MB). Trình duyệt nén gzip khi tải nên thực tế nhỏ hơn.

### Xuất bản APK (Android)
1. Cài **JDK 17** (ví dụ Eclipse Temurin, miễn phí) và **Android SDK command-line tools** (miễn phí). Cài các gói: `platform-tools`, `build-tools 36.1.0`, `platforms android-36` (bằng `sdkmanager` hoặc `android sdk install build-tools/36.1.0 platforms/android-36`).
2. Trong Godot: Editor Settings → Export → Android: điền đường dẫn **Java SDK** và **Android SDK**.
3. Tạo keystore debug (một lần):
   ```
   keytool -genkeypair -keystore debug.keystore -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
   ```
   rồi điền đường dẫn vào Editor Settings → Export → Android → Debug Keystore.
4. Xuất:
   ```
   C:\Tools\Godot\godot_console.exe --headless --export-debug "Android APK" build/android/gio-bien.apk
   ```
   Cài lên máy: chép file APK sang điện thoại và mở, hoặc `adb install build/android/gio-bien.apk`.
5. Bản phát hành: tạo keystore riêng (giữ kỹ, mất là không cập nhật được app), điền vào preset (Release Keystore), dùng `--export-release`.
6. Dung lượng hiện tại: khoảng **27 MB** (chỉ arm64-v8a).

### Đưa lên GitHub (đang dùng)
- Bản web nằm ở nhánh `gh-pages` (chỉ chứa các file trong `build/web` và `.nojekyll`), GitHub Pages phục vụ nhánh này.
- APK đính kèm trong GitHub Releases (`gh release create vX.Y.Z build/android/gio-bien.apk`).

### Đưa lên itch.io
1. Nén **nội dung** thư mục `build/web` (không nén cả thư mục) thành `gio-bien-web.zip`.
2. Trên itch.io: tạo project mới, Kind of project = **HTML**, tải zip lên, tick "This file will be played in the browser".
3. Viewport khuyên dùng 1280 × 720, bật "Fullscreen button". Không cần bật SharedArrayBuffer (bản này không dùng luồng).
4. Có thể tải thêm file APK cho người chơi Android.

### Ghi chú về CH Play (Google Play)
- Google Play yêu cầu file **AAB**, không nhận APK. Preset **Android AAB** đã có sẵn nhưng cần bản dựng Gradle: Project → Install Android Build Template, rồi xuất bằng preset đó.
- Cần tài khoản nhà phát triển Google Play (phí đăng ký một lần), keystore phát hành, chính sách quyền riêng tư (game không thu thập dữ liệu cá nhân, không kết nối mạng), ảnh chụp màn hình và mô tả.
- Mức API đích phải theo yêu cầu hiện hành của Google Play; preset hiện nhắm Android 16 (API 36).

---

## English

An educational 3D business sim with a story. You are a final-year economics student back in the seaside town of Gió Biển after your grandmother's death, with 28 days to repay the 20 million đồng debt on her café. Made with Godot 4.8 (standard build, not .NET); runs on desktop, web browsers and Android.

- Full spec: `GDD.md` (Vietnamese). Decisions and progress: `DECISIONS.md`. Asset licences: `CREDITS.md`.

### Install and run
1. Download Godot 4.8 (standard, Windows) from godotengine.org and unzip it (e.g. to `C:\Tools\Godot`).
2. Open Godot, click Import, pick `project.godot` in this folder, then press Run (F5).
3. On first launch the game asks for a language (change it later in Settings).

Tests (GUT):
```
C:\Tools\Godot\godot_console.exe --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
```
Headless simulation (strategies `idle`, `default`, `community`, `dirty`):
```
C:\Tools\Godot\godot_console.exe --headless --script res://tools/simulate.gd -- --seed 42 --strategy default --days 28
```

### How to play
- **Move**: WASD or arrow keys. First-person view by default: move the mouse to look. **V** (or the "View" button) switches to the over-the-shoulder view; scroll to zoom.
- **Interact**: stand near a person or a door and press **E** (or left-click). Enter buildings to look inside.
- **Mouse cursor**: hold **Alt** to click on-screen buttons. Esc opens Settings.
- **Shortcuts**: C counter, Tab notebook, M map, P phone.
- **Phones / tablets**: left half of the screen is a joystick, drag the right half to look, tap a person to walk over and talk.
- **A day**: prepare in the morning (stock, prices, shifts), press "Start day", the café is open 8:00 to 21:00, read the report in the evening. One game hour is 10 seconds at x1.
- **Goal**: repay the debt by day 28, keep the town alive (Vitality), and decide the fate of Hải Long's resort project. There are 5 endings.
- The game saves every evening and regularly during the day. On launch it asks whether to continue or start over. Manual save/load is in Settings.
- **Data export** (for research): Settings or the end screen → "Export data" writes 3 files: `log_<session>.json`, `day_summary_<session>.csv`, `weekly_<session>.csv`. On the web they download; on Android they go to Downloads (or the text is shown to copy); on desktop they go to `user://exports` and the folder opens.

### Editing content (JSON)
All content lives in `data/`; no code changes needed. Every text has `vi` and `en`. See the table in the Vietnamese section for what each file holds; `translations/strings.csv` holds the UI text (`vi`, `en` columns). After editing it, open Godot once (or run `godot_console.exe --headless --import`) and run the tests, which check that every key has both languages.

### Balancing
Edit `data/balance.json`, run the simulation with the 4 strategies (at most 10 seeds at a time), and keep the targets: `idle` usually goes bankrupt (E5), `default` survives (E2/E3), `community` reaches E1, `dirty` has the lowest ethics score. Current results are in `DECISIONS.md`. Run all tests afterwards.

### Web build
1. Install the Godot 4.8 export templates (Editor → Manage Export Templates → Download).
2. `C:\Tools\Godot\godot_console.exe --headless --export-release "Web" build/web/index.html`
3. Serve it locally (`cd build/web` then `python -m http.server 8000`) and open `http://localhost:8000`. Opening the file directly does not work.
4. Current size: about **32 MB** (index.wasm 31 MB, index.pck 0.8 MB), smaller over the wire with gzip.

### APK build (Android)
1. Install **JDK 17** (e.g. Eclipse Temurin) and the **Android SDK command-line tools**, then the packages `platform-tools`, `build-tools 36.1.0`, `platforms android-36`.
2. Godot: Editor Settings → Export → Android: set the **Java SDK** and **Android SDK** paths.
3. Make a debug keystore once (see the `keytool` command above) and set it under Export → Android → Debug Keystore.
4. `C:\Tools\Godot\godot_console.exe --headless --export-debug "Android APK" build/android/gio-bien.apk`, then copy the APK to the phone or `adb install` it.
5. For a release: make your own keystore (keep it safe), set it as Release Keystore in the preset, and use `--export-release`.
6. Current size: about **27 MB** (arm64-v8a only).

### Publishing on itch.io
Zip the **contents** of `build/web` (not the folder itself), create an itch.io project of kind **HTML**, upload the zip and tick "This file will be played in the browser". Use a 1280 × 720 viewport with the fullscreen button. SharedArrayBuffer is not needed (single-threaded build). You can also upload the APK.

### Notes on Google Play
Google Play takes **AAB** files, not APKs. The **Android AAB** preset is ready but needs a Gradle build (Project → Install Android Build Template). You also need a Google Play developer account (one-time fee), a release keystore, a privacy policy (the game collects no personal data and uses no network), screenshots and a store listing. The target API level must meet Google Play's current requirement; the preset targets Android 16 (API 36).

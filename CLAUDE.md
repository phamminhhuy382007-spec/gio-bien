# Dự án: Gió Biển – Quán Của Bà

## Đọc trước khi làm
- Đặc tả đầy đủ nằm trong `GDD.md`. Làm đúng theo đó, theo thứ tự các mốc ở mục 22.
- Quyết định tự chọn ghi vào `DECISIONS.md`. Trước khi làm tiếp ở phiên mới, đọc `DECISIONS.md` để biết đã làm tới đâu.

## Môi trường
- Hệ điều hành: Windows.
- Godot (bản thường, không phải .NET), dùng bản console để thấy log khi chạy headless:
  `C:\Tools\Godot\godot_console.exe`
  (Nếu đường dẫn này sai, hỏi tôi, đừng tự cài Godot khác.)
- Lệnh test: `C:\Tools\Godot\godot_console.exe --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
- Lệnh mô phỏng: `C:\Tools\Godot\godot_console.exe --headless --script res://tools/simulate.gd -- --seed 42 --strategy default --days 28`
- Máy cấu hình yếu: không chạy nhiều tiến trình Godot cùng lúc, không chạy mô phỏng quá 10 seed một lần.

## Quy tắc làm việc
- Trả lời và báo cáo cho tôi bằng tiếng Việt, ngắn, đi thẳng vào vấn đề.
- Làm xong mỗi mốc thì dừng lại, báo cáo tiêu chí đạt/chưa đạt và danh sách việc [NGƯỜI KIỂM TRA], chờ tôi đồng ý mới sang mốc sau.
- Sau mỗi mốc đạt, tạo một git commit với tên "Mốc X: ...".
- Không dùng thư viện, dịch vụ hay asset trả phí. Thứ gì tải về phải có giấy phép mở và ghi vào `CREDITS.md`.
- Không xóa file ngoài thư mục dự án.

# FSBrowser v1.1 — Màn hình Thiết bị + Sửa file text

Bản này thêm 2 tính năng vào FSBrowser, toàn bộ dùng API công khai của Apple.
Không jailbreak, không private API, không entitlement mới, không đọc ngoài sandbox.

## Tính năng mới

### 1. Màn hình "Thiết bị" (Device)
- Mở từ màn hình Locations, mục mới **Device** (ngay dưới thẻ dung lượng).
- Hiển thị: tên máy, model (vd iPhone 12 Pro Max), mã model (`iPhone13,4`),
  iOS, thời gian máy đã chạy, pin (% + trạng thái sạc), RAM, số nhân CPU,
  ngôn ngữ/múi giờ, phiên bản app + bundle id.
- Kèm dung lượng từng thư mục (Documents, Library, Caches, Temporary,
  App Bundle) — tính trực tiếp trên máy, chạy nền, có thể hủy khi thoát màn hình.
- Nguồn dữ liệu: `UIDevice`, `ProcessInfo`, `FileManager`. Không đọc `/`, `/var`,
  `/System` hay dữ liệu app khác.

### 2. Sửa file text ngay trong app
- Mở một file text, bấm nút bút chì (pencil) trên thanh công cụ để sửa,
  bấm Save là ghi lại vào đúng file đó.
- Chỉ hiện nút sửa khi: file là text UTF-8, đã load đủ (không bị cắt ngắn),
  và nằm trong thư mục được phép ghi. File trong App Bundle, file quá lớn
  (xem trước chỉ load phần đầu), file UTF-16 thì không có nút sửa — để tránh
  ghi đè làm mất dữ liệu.
- Sau khi lưu, màn hình xem trước tự tải lại nội dung mới.

### Version
- `MARKETING_VERSION` 1.0 → **1.1**, `CURRENT_PROJECT_VERSION` 1 → **2**
  (trong `project.yml`, màn hình About sẽ hiện 1.1 (2)).

## File trong zip này

Cấu trúc thư mục trong zip giống hệt repo, chép đè vào là xong.

**File mới (3):**
- `FSBrowser/Services/DeviceInfoService.swift` — đọc thông tin thiết bị + tên model.
- `FSBrowser/Views/DeviceInfoView.swift` — màn hình Thiết bị.
- `FSBrowser/Views/TextEditorView.swift` — màn hình sửa text.

**File sửa (6):**
- `FSBrowser/Services/FileSystemService.swift` — thêm `folderSize(at:)` và `writeText(_:to:)`.
- `FSBrowser/Views/LocationsView.swift` — thêm mục Device + điều hướng tới màn hình Thiết bị.
- `FSBrowser/Models/BrowseRoute.swift` — thêm route `.device`.
- `FSBrowser/Views/FilePreviewView.swift` — thêm nút Edit + mở TextEditorView.
- `project.yml` — version 1.1 (build 2).
- `README.md` — mô tả 2 tính năng mới.

## Cách áp dụng

**Cách 1 — đưa cho Cursor (khuyên dùng):** đưa zip này cho Cursor, bảo
"áp dụng các thay đổi này vào project FSBrowser", rồi Cursor push lên GitHub
như mọi lần. Workflow Build unsigned IPA tự chạy.

**Cách 2 — chép tay:** giải nén zip, chép 3 file mới vào đúng thư mục
`FSBrowser/Services` và `FSBrowser/Views`, chép đè 6 file còn lại vào đúng
 vị trí của chúng trong project, rồi push lên GitHub.

**Lưu ý khi build:**
- Trên GitHub Actions không cần làm gì thêm: workflow chạy XcodeGen nên
  3 file Swift mới được nhận tự động (vì `project.yml` khai `sources: FSBrowser`).
- Build trên máy Mac bằng file `FSBrowser.xcodeproj` đã commit: chạy
  `xcodegen generate` trước để project nhận file mới, hoặc kéo 3 file mới
  vào target FSBrowser trong Xcode.

## Kiểm tra sau khi cài IPA mới (báo 1 / 2 / 3)

1. **Màn hình Thiết bị:** mở app → mục **Device** → thấy tên máy, model,
   iOS, pin, RAM, dung lượng từng thư mục (lúc đầu hiện "Calculating…"
   rồi ra số). Bấm nút refresh (mũi tên tròn) để tải lại.
2. **Sửa file text:** vào Documents, mở một file `.txt` → bấm bút chì →
   sửa vài chữ → Save → nội dung đổi ngay. Mở lại bằng Files app để
   đối chiếu.
3. **Chỗ không được sửa:** mở file trong App Bundle và file text rất lớn
   (trên ~256 KB) → không có nút bút chì.

Báo theo mẫu quen thuộc: 1 = chạy đúng cả 3 mục, 2 = lỗi + ảnh toàn màn hình,
3 = chưa thử.

## Giới hạn cần nói rõ

- Code viết theo đúng pattern sẵn có của project, nhưng **không biên dịch
  được ở máy này** (không có Xcode trên Linux). Bước kiểm tra thật sự là
  workflow GitHub Actions build IPA. Nếu build báo lỗi, gửi log build cho
  mình, mình sửa theo log.
- Dung lượng thư mục tính bằng `totalFileAllocatedSize` (dung lượng chiếm
  trên ổ), nên số có thể hơi khác con số trong Settings của iOS.
- Tên model tra từ bảng mã có sẵn (iPhone 11 → iPhone 17/Air, iPad, iPod);
  máy mới hơn bảng thì hiện mã gốc (vd `iPhone19,1`) thay vì tên.

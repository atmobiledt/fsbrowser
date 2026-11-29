# AT AppGroup Explorer

SwiftUI app that browses **one App Group container this app is entitled to**, using the public API `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)`. It does not list other apps' containers, and it does not use private frameworks or sandbox-escape code.

**Deployment target: iOS 17.0.** The in-app “iOS 27 READY” badge is a product label only. This project does not require an iOS 27 SDK. GitHub Actions uses the Xcode that ships on `macos-latest`.

**Bundle id:** `com.atmobile.ATAppGroupExplorer`  
**Entitlement placeholder:** `group.com.example.atmobile` — replace this with an App Group your Team has actually registered. The placeholder does not grant access by itself.

This copy lives in the folder `ATAppGroupExplorer/` of [atmobiledt/fsbrowser](https://github.com/atmobiledt/fsbrowser) because a new repository could not be created from this environment. The folder is laid out so it can be moved to its own repo later. The workflow that actually runs here is [`.github/workflows/build-atappgroup-explorer-ipa.yml`](../.github/workflows/build-atappgroup-explorer-ipa.yml) at the **fsbrowser repository root** (GitHub does not run a workflow nested inside this folder). [`ATAppGroupExplorer/.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml) is the workflow to keep if you split this folder into `atmobiledt/ATAppGroupExplorer`.

## English

### What it does

- Connect to an App Group by identifier.
- Browse subfolders, search by name, and show file size.
- Preview TXT, JSON, XML, LOG, CSV, and PLIST (preview limit 2 MB).
- Share a file with the system share sheet.
- Read only. It does not edit or delete files.

The text field does not grant access. iOS returns a container URL only when the installed app's signature, entitlements, and provisioning profile include that group.

### App Groups and a free AltStore / SideStore signature

A free Apple ID can install the unsigned IPA after AltStore or SideStore re-signs it, and that signature **expires after 7 days**. Refresh in AltStore or SideStore before it expires.

**App Groups usually do not work with that free signature.** Personal / free teams cannot enable the App Groups capability, so `containerURL(forSecurityApplicationGroupIdentifier:)` returns nil and the app shows the connection error. A paid Apple Developer Program membership is required to register an App Group, turn it on for App ID `com.atmobile.ATAppGroupExplorer`, and sign a profile that contains `com.apple.security.application-groups`. Until then the app can install, but it cannot open a shared container.

### Download the CI artifact

1. Open [Actions for atmobiledt/fsbrowser](https://github.com/atmobiledt/fsbrowser/actions).
2. Open the workflow **Build AT AppGroup Explorer unsigned IPA**.
3. Open the latest green run (branch `cursor/at-appgroup-explorer-5ae3` or `main` after merge).
4. Download the artifact **ATAppGroupExplorer-unsigned-ipa**.
5. Unzip the download if the browser wrapped it. The file you want is `ATAppGroupExplorer-unsigned.ipa`.

The IPA is unsigned. Install it with AltStore or SideStore, not by tapping it in Files.

### AltStore / SideStore (7-day re-sign)

Free Apple IDs are also limited to a few sideloaded apps at once and a small number of new app ids per week. Pick a unique bundle id if registration says the id is already in use.

**AltStore**

1. Install [AltServer](https://altstore.io) and AltStore, then sign in with your Apple ID (use an app-specific password if two-factor authentication is on).
2. Open `ATAppGroupExplorer-unsigned.ipa` in AltStore (share sheet, or **+** in My Apps).
3. Trust the developer if iOS asks: **Settings → General → VPN & Device Management**.
4. Before 7 days pass, connect to AltServer and refresh the app in AltStore.

**SideStore**

1. Install SideStore from [sidestore.io](https://sidestore.io) and sign in with your Apple ID. Follow that guide for the pairing file; the steps change when Apple changes pairing.
2. Import `ATAppGroupExplorer-unsigned.ipa` and install it.
3. Trust the developer under **Settings → General → VPN & Device Management** if iOS asks.
4. Refresh in SideStore before the 7-day signature expires.

### Change the bundle id and the App Group id

**Bundle id** (`com.atmobile.ATAppGroupExplorer`):

1. In `ATAppGroupExplorer.xcodeproj/project.pbxproj`, replace `PRODUCT_BUNDLE_IDENTIFIER` in both the Debug and Release target configurations.
2. Register that exact id as an App ID in Certificates, Identifiers & Profiles.

**App Group id** (placeholder `group.com.example.atmobile`):

1. In the Apple Developer account, create an App Group you own, for example `group.com.yourname.atmobile.shared`.
2. Enable App Groups on the app's App ID and select that group. Regenerate the provisioning profile if you sign manually.
3. Replace `group.com.example.atmobile` in `ATAppGroupExplorer/ATAppGroupExplorer.entitlements`.
4. The in-app field defaults to the same string in `GroupAccessView.swift` (`@AppStorage("lastGroupIdentifier")`). Change that default or type the real id on first launch. The entitlement, the profile, and the text you enter must match.

The unsigned CI build passes `CODE_SIGN_ENTITLEMENTS=` so Xcode can package an IPA without a team. That IPA does not carry a usable App Group entitlement until you re-sign it with a profile that includes the group.

---

## Tiếng Việt

Ứng dụng SwiftUI duyệt **một App Group container mà chính ứng dụng đã được cấp entitlement**, qua API công khai `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)`. Ứng dụng không liệt kê container của ứng dụng khác, không liên kết private framework, và không chứa mã thoát sandbox.

**Deployment target: iOS 17.0.** Nhãn “iOS 27 READY” trên màn hình chỉ là nhãn sản phẩm. Dự án không yêu cầu SDK iOS 27. GitHub Actions dùng Xcode có sẵn trên `macos-latest`.

**Bundle id:** `com.atmobile.ATAppGroupExplorer`  
**App Group trong entitlement (placeholder):** `group.com.example.atmobile`. Bạn phải thay bằng App Group thật mà Team của bạn đã đăng ký. Chuỗi mẫu không tự cấp quyền.

Bản này nằm trong thư mục `ATAppGroupExplorer/` của repo [atmobiledt/fsbrowser](https://github.com/atmobiledt/fsbrowser) vì môi trường này không tạo được repository mới. Thư mục đã được bố trí để có thể tách sang repo riêng sau. Workflow đang chạy là file ở **gốc repo fsbrowser**: [`.github/workflows/build-atappgroup-explorer-ipa.yml`](../.github/workflows/build-atappgroup-explorer-ipa.yml). GitHub không chạy workflow nằm sâu trong thư mục này. File [`ATAppGroupExplorer/.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml) dùng khi bạn chuyển thư mục sang repo `atmobiledt/ATAppGroupExplorer`.

### Tính năng

- Kết nối App Group bằng identifier.
- Duyệt thư mục con, tìm theo tên file, xem kích thước.
- Xem trước TXT, JSON, XML, LOG, CSV và PLIST (giới hạn xem trước 2 MB).
- Chia sẻ / xuất file qua Share Sheet của iOS.
- Chỉ đọc. Ứng dụng không sửa và không xóa file nguồn.

Ô nhập identifier không cấp quyền. iOS chỉ trả về URL container khi chữ ký, entitlement và provisioning profile của bản đã cài có đúng group đó.

### App Groups và chữ ký miễn phí của AltStore / SideStore

Apple ID miễn phí vẫn cài được IPA chưa ký sau khi AltStore hoặc SideStore ký lại. Chữ ký đó **hết hạn sau 7 ngày**. Hãy refresh trong AltStore hoặc SideStore trước khi hết hạn, nếu không app sẽ không mở.

**App Groups thường không hoạt động với chữ ký miễn phí.** Team cá nhân / Apple ID miễn phí không bật được capability App Groups, nên `containerURL(forSecurityApplicationGroupIdentifier:)` trả về nil và app báo không kết nối được. Cần tài khoản Apple Developer Program (trả phí) để đăng ký App Group, bật capability cho App ID `com.atmobile.ATAppGroupExplorer`, và ký profile có `com.apple.security.application-groups`. Trước khi có profile đó, app có thể cài được nhưng không mở được container chia sẻ.

### Tải artifact từ CI

1. Mở [Actions của atmobiledt/fsbrowser](https://github.com/atmobiledt/fsbrowser/actions).
2. Chọn workflow **Build AT AppGroup Explorer unsigned IPA**.
3. Mở lần chạy màu xanh mới nhất (nhánh `cursor/at-appgroup-explorer-5ae3`, hoặc `main` sau khi merge).
4. Tải artifact **ATAppGroupExplorer-unsigned-ipa**.
5. Giải nén nếu trình duyệt bọc thêm một lớp zip. File cần dùng là `ATAppGroupExplorer-unsigned.ipa`.

IPA chưa được ký. Cài bằng AltStore hoặc SideStore, không mở trực tiếp từ ứng dụng Files.

### AltStore / SideStore — ký lại mỗi 7 ngày

Apple ID miễn phí còn giới hạn số app sideload cùng lúc và số App ID mới mỗi tuần. Nếu báo bundle id đã được dùng, hãy đổi sang id riêng của bạn.

**AltStore**

1. Cài [AltServer](https://altstore.io) và AltStore, đăng nhập Apple ID (dùng mật khẩu ứng dụng nếu bật xác thực hai lớp).
2. Mở `ATAppGroupExplorer-unsigned.ipa` bằng AltStore (Share Sheet, hoặc nút **+** trong My Apps).
3. Nếu iOS hỏi, tin cậy nhà phát triển: **Cài đặt → Cài đặt chung → VPN & Quản lý thiết bị**.
4. Trước khi đủ 7 ngày, kết nối AltServer và refresh app trong AltStore.

**SideStore**

1. Cài SideStore theo [sidestore.io](https://sidestore.io) và đăng nhập Apple ID. Làm đúng bước pairing file trên trang đó vì các bước đổi khi Apple đổi cơ chế pairing.
2. Nhập `ATAppGroupExplorer-unsigned.ipa` rồi cài.
3. Tin cậy nhà phát triển trong **Cài đặt → Cài đặt chung → VPN & Quản lý thiết bị** nếu iOS hỏi.
4. Refresh trong SideStore trước khi chữ ký 7 ngày hết hạn.

### Đổi bundle id và App Group id

**Bundle id** (hiện tại `com.atmobile.ATAppGroupExplorer`):

1. Trong `ATAppGroupExplorer.xcodeproj/project.pbxproj`, sửa `PRODUCT_BUNDLE_IDENTIFIER` ở cả cấu hình Debug và Release của target.
2. Đăng ký đúng chuỗi đó thành App ID trong Certificates, Identifiers & Profiles.

**App Group id** (placeholder `group.com.example.atmobile`):

1. Trong tài khoản Apple Developer, tạo App Group bạn sở hữu, ví dụ `group.com.tenban.atmobile.shared`.
2. Bật App Groups trên App ID của ứng dụng và chọn group vừa tạo. Nếu ký profile thủ công, tạo lại provisioning profile sau khi đổi capability.
3. Thay `group.com.example.atmobile` trong `ATAppGroupExplorer/ATAppGroupExplorer.entitlements`.
4. Ô nhập trong app mặc định cùng chuỗi đó, khai báo ở `GroupAccessView.swift` (`@AppStorage("lastGroupIdentifier")`). Sửa giá trị mặc định hoặc gõ id thật ở lần mở đầu. Entitlement, profile và chuỗi bạn nhập phải khớp từng ký tự.

Bản CI chưa ký truyền `CODE_SIGN_ENTITLEMENTS=` để Xcode đóng IPA mà không cần Team. IPA đó chưa mang entitlement App Group dùng được cho đến khi bạn ký lại bằng profile có group.

### Build trên Mac

Mở `ATAppGroupExplorer.xcodeproj` bằng Xcode, chọn Team, bật Automatically manage signing, rồi thay App Group như trên. Destination khi chạy thử là thiết bị thật. Kiểm tra sau khi archive:

```bash
codesign --display --entitlements :- /path/to/ATAppGroupExplorer.app
```

`com.apple.security.application-groups` phải chứa đúng identifier, và provisioning profile phải cho phép entitlement đó.

### Build IPA chưa ký

Script [`scripts/build-unsigned-ipa.sh`](scripts/build-unsigned-ipa.sh) build project đã commit (XcodeGen chỉ chạy khi máy có `xcodegen` và có `project.yml`). Lệnh dùng `CODE_SIGNING_ALLOWED=NO`, destination `generic/platform=iOS`, rồi nén `Payload/ATAppGroupExplorer.app` thành `build/ATAppGroupExplorer-unsigned.ipa`. Nếu `xcodebuild archive` không ra app, script build lại bằng `xcodebuild build` với cùng bộ tham số ký.

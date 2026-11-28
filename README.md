# FSBrowser

FSBrowser is an iPhone file browser for the app sandbox. It lists Documents, Library, Caches, Temporary, and the read-only app bundle, and it can open extra folders you pick in the Files app. It is a normal App Store-style app: no jailbreak, no private APIs, and no entitlements that need a paid Apple Developer account.

You can build an unsigned IPA on GitHub Actions (no Mac required) and install it with AltStore or SideStore using a free Apple ID.

Deployment target: **iOS 16.0**. Bundle id: **`com.example.fsbrowser`**. Display name: **FSBrowser**.

## What it can see

The app only touches files iOS already allows:

| Location | Access |
| --- | --- |
| Documents | Read and write. Also visible in the Files app under On My iPhone, because `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` are on. |
| Library | Read and write. Preferences and support files. |
| Caches | Read and write. iOS may delete these. |
| Temporary | Read and write. Scratch space for this app. |
| App bundle | Read only. The installed `.app` package. |
| Folders from Files | Whatever the document picker grants. The grant is stored as a security-scoped bookmark and can be removed without deleting the files. |

It does not read `/`, `/var`, `/System`, or other apps' containers, and it does not link private frameworks. File operations use `FileManager` inside those roots. Free and total space come from `URLResourceValues.volumeAvailableCapacity` and `volumeTotalCapacity` on the Documents volume (falling back to `volumeAvailableCapacityForImportantUsage` only when the available-capacity value is missing).

There is no App Group, iCloud container, or push entitlement.

## What you can do in the app

- Browse a folder with name, type icon, size, and modified date. Sort by name, size, or date. Search the current folder. Show hidden files from the sort menu.
- Preview text in a scrollable monospaced view, with a hex toggle. Large text files show a prefix rather than loading the whole file.
- Edit a text file in place from its preview (pencil button). Editing is only offered for a fully loaded UTF-8 text file in a writable folder; truncated previews and UTF-16 files stay read-only so a save cannot lose data.
- Open the Device screen from Locations to see the device name, model, iOS version, uptime, battery, memory, processors, locale, time zone, and a per-folder storage breakdown (Documents, Library, Caches, Temporary, App Bundle). All values come from public APIs (`UIDevice`, `ProcessInfo`, `FileManager`); folder sizes are calculated on the device.
- Preview images. PDFs and other types open in Quick Look (`QLPreviewController`). If a file cannot be previewed, the app shows metadata and still offers hex and Quick Look.
- Create a folder, rename, duplicate, copy, move, and delete (delete asks first). The app bundle stays read-only. Failures show an alert instead of crashing.
- Import files with the system document picker, and share or export with Share Link and the system share sheet.
- Open an item's details: full path, size, created and modified dates, POSIX permissions, and UTI.
- Read a short About screen that restates this sandbox limit.

## Project layout

```
project.yml                         XcodeGen spec. Change the bundle id and display name here.
FSBrowser.xcodeproj                 Generated project, committed so the app builds without XcodeGen.
FSBrowser/                          SwiftUI app (views, FileSystemService, bookmark store).
FSBrowser/Services/DeviceInfoService.swift   Device and system info from public APIs.
FSBrowser/Views/DeviceInfoView.swift         Device screen with storage breakdown.
FSBrowser/Views/TextEditorView.swift         In-place text editor.
FSBrowser/Info.plist                Display name variable, file sharing, usage strings.
scripts/build-unsigned-ipa.sh       Archive (or build) without signing and zip the IPA.
.github/workflows/build-ipa.yml     macOS GitHub Actions job that uploads the IPA.
```

`FileSystemService` performs the file operations. Views keep the screens (locations, browser, preview, details, folder picker, about) separate from that work.

## Change the bundle id and display name

Do this **before** you rely on a sideload install. A free Apple ID registers the bundle id to your account. `com.example.fsbrowser` is a placeholder and can collide with someone else's registration. Pick a unique id such as `com.yourname.fsbrowser`.

1. In [`project.yml`](project.yml), edit:
   - `PRODUCT_BUNDLE_IDENTIFIER` (bundle id)
   - `APP_DISPLAY_NAME` (name under the icon)
2. [`FSBrowser/Info.plist`](FSBrowser/Info.plist) already sets `CFBundleDisplayName` to `$(APP_DISPLAY_NAME)` and `CFBundleIdentifier` to `$(PRODUCT_BUNDLE_IDENTIFIER)`. You can replace `$(APP_DISPLAY_NAME)` with a literal string instead of using the build setting.
3. Push the change. GitHub Actions runs XcodeGen, so the IPA picks up `project.yml`. On a Mac you can regenerate locally with `xcodegen generate`, or build the committed project after editing the same settings in the target's Build Settings.

The About screen shows the display name and bundle id of the build you installed, so you can confirm the change.

## Unsigned IPA from GitHub Actions

The workflow [`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml) runs on `macos-latest` for pushes, pull requests, and manual runs.

It installs **XcodeGen 2.49.0** from the pinned GitHub release, regenerates the project, and runs [`scripts/build-unsigned-ipa.sh`](scripts/build-unsigned-ipa.sh). That script archives for `generic/platform=iOS` with `CODE_SIGNING_ALLOWED=NO` (and the related signing overrides), then zips the `.app` into an unsigned `Payload/FSBrowser.app` archive named `build/FSBrowser-unsigned.ipa`. If archiving rejects unsigned apps, the script builds with the same overrides and packages that product instead. The IPA is still unsigned.

The job uploads the artifact **`FSBrowser-unsigned-ipa`** (the file inside is `FSBrowser-unsigned.ipa`). Artifacts are kept for 14 days.

### Download the artifact

1. Open the repository on GitHub and go to **Actions**.
2. If GitHub says Actions are disabled, open **Settings → Actions → General** and allow actions, then re-run the workflow (or push an empty commit). New or private repositories sometimes start with Actions turned off. You also need to approve the first run if GitHub holds it for review.
3. Open the latest **Build unsigned IPA** run and wait until it is green.
4. Download **FSBrowser-unsigned-ipa** from the run's Artifacts section.
5. Unzip that download if your browser wrapped it. You want the file named `FSBrowser-unsigned.ipa`.

The IPA is not signed. Do not expect it to install from the Files app alone. AltStore or SideStore signs it with your Apple ID.

## Sideload with AltStore or SideStore

A free Apple ID can install this app. Apps signed that way **expire after 7 days**. Refresh the app in AltStore or SideStore before it expires or it will stop launching. Free accounts are also limited to a few sideloaded apps at once (Apple's current free limit is 3) and a small number of new app ids per week. A paid developer account is not required for this app.

Use a unique bundle id (see above) if registration fails with an error that the id is already in use.

### AltStore

AltStore's first install uses AltServer on a computer. There is a Windows build, so this does not require a Mac. After that, refreshing still uses AltServer unless you move to SideStore.

1. Install [AltServer](https://altstore.io) on Windows (or a Mac, if you have one later) and install AltStore on the iPhone. Sign in with your Apple ID inside AltStore. Use an app-specific password if your Apple ID has two-factor authentication.
2. Download `FSBrowser-unsigned.ipa` onto the iPhone, or onto the computer and AirDrop it across.
3. Open the IPA with AltStore (Share sheet → AltStore, or the **+** button in My Apps).
4. Wait for AltStore to sign and install FSBrowser. Trust the developer if iOS asks: **Settings → General → VPN & Device Management**.
5. Before the 7 days are up, connect to AltServer and refresh the app in AltStore.

### SideStore

SideStore refreshes on the phone after a one-time pairing setup, which is the better fit if you do not want a computer in the loop every week. Follow the current install steps at [sidestore.io](https://sidestore.io). They change as Apple changes pairing, so use that guide for the pairing file and the SideStore IPA itself.

1. Install SideStore and sign in with your free Apple ID.
2. Import `FSBrowser-unsigned.ipa` (Files share sheet, or SideStore's add button).
3. Install, then trust the developer under **Settings → General → VPN & Device Management** if iOS asks.
4. Refresh in SideStore before the 7-day signature expires. Keep the refresh shortcut or VPN setup that the SideStore guide describes, or the refresh cannot reach Apple.

Documents you create in FSBrowser also show up in the Files app under On My iPhone → FSBrowser (or whatever display name you set).

## Build on a Mac later

Requirements: Xcode 15 or newer (the project format is the usual `project.pbxproj`; XcodeGen 2.42 or newer can regenerate it). The committed `FSBrowser.xcodeproj` builds without XcodeGen.

```bash
git clone https://github.com/atmobiledt/fsbrowser.git
cd fsbrowser

# Optional. CI does this for you. Skip it to use the committed project.
brew install xcodegen   # or install the 2.49.0 release
xcodegen generate

open FSBrowser.xcodeproj
```

In Xcode, select the FSBrowser target, set your Team if you want to run on a device, and run. The simulator does not need a team. An unsigned IPA for sideloading:

```bash
bash scripts/build-unsigned-ipa.sh
```

The IPA is written to `build/FSBrowser-unsigned.ipa`. `build/` is gitignored.

To run on your own device from Xcode, set a development team on the target. Leave the entitlements file unset. This app does not need extra capabilities.

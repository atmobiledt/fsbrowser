#!/usr/bin/env bash
# Build an unsigned iOS IPA for sideloading (AltStore / SideStore).
#
# 1. Regenerate FSBrowser.xcodeproj with XcodeGen when it is installed.
# 2. Archive for a generic iOS device with code signing disabled.
# 3. Zip the .app as Payload/FSBrowser.app -> build/FSBrowser-unsigned.ipa.
#
# If `xcodebuild archive` refuses to skip signing, the script falls back to
# `xcodebuild build` with the same signing overrides and packages that .app.
# The IPA is still unsigned: no development team and no provisioning profile.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

PROJECT="FSBrowser.xcodeproj"
SCHEME="FSBrowser"
CONFIGURATION="${CONFIGURATION:-Release}"
BUILD_DIR="$ROOT/build"
ARCHIVE_PATH="$BUILD_DIR/FSBrowser.xcarchive"
DERIVED_DATA="$BUILD_DIR/DerivedData"
IPA_PATH="$BUILD_DIR/FSBrowser-unsigned.ipa"
STAGING="$BUILD_DIR/staging"

SIGNING_OVERRIDES=(
  CODE_SIGNING_ALLOWED=NO
  CODE_SIGNING_REQUIRED=NO
  "CODE_SIGN_IDENTITY="
  "CODE_SIGN_ENTITLEMENTS="
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
  AD_HOC_CODE_SIGNING_ALLOWED=YES
  "DEVELOPMENT_TEAM="
)

if command -v xcodegen >/dev/null 2>&1; then
  echo "Generating Xcode project with $(xcodegen --version)"
  xcodegen generate --spec "$ROOT/project.yml"
else
  echo "XcodeGen not found; using the committed $PROJECT"
fi

rm -rf "$ARCHIVE_PATH" "$DERIVED_DATA" "$STAGING" "$IPA_PATH"
mkdir -p "$BUILD_DIR"

package_ipa() {
  local app_path="$1"
  if [[ ! -d "$app_path" ]]; then
    echo "error: app not found at $app_path" >&2
    exit 1
  fi
  mkdir -p "$STAGING/Payload"
  rm -rf "$STAGING/Payload/FSBrowser.app"
  cp -R "$app_path" "$STAGING/Payload/FSBrowser.app"
  # Drop any signature the toolchain may have left so AltStore/SideStore can resign.
  rm -rf "$STAGING/Payload/FSBrowser.app/_CodeSignature"
  rm -f "$STAGING/Payload/FSBrowser.app/embedded.mobileprovision"
  if command -v xattr >/dev/null 2>&1; then
    xattr -cr "$STAGING/Payload/FSBrowser.app" || true
  fi
  (
    cd "$STAGING"
    # -y stores symlinks as links, which an .app bundle requires.
    zip -r -y -q "$IPA_PATH" Payload
  )
  rm -rf "$STAGING"
  echo "Unsigned IPA: $IPA_PATH"
  unzip -l "$IPA_PATH" | head -n 20 || true
}

find_app() {
  local root="$1"
  local found=""
  local candidate
  while IFS= read -r candidate; do
    found="$candidate"
    break
  done < <(find "$root" -type d -name "FSBrowser.app" 2>/dev/null || true)
  printf "%s" "$found"
}

echo "Archiving $SCHEME ($CONFIGURATION) for generic/platform=iOS without code signing"
set +e
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "generic/platform=iOS" \
  -archivePath "$ARCHIVE_PATH" \
  archive \
  "${SIGNING_OVERRIDES[@]}"
archive_status=$?
set -e

app_path=""
if [[ "$archive_status" -eq 0 && -d "$ARCHIVE_PATH" ]]; then
  app_path="$(find_app "$ARCHIVE_PATH/Products")"
fi

if [[ -z "$app_path" ]]; then
  echo "Archive did not produce FSBrowser.app (exit $archive_status)."
  echo "Building with xcodebuild build and the same signing overrides."
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" \
    -destination "generic/platform=iOS" \
    -derivedDataPath "$DERIVED_DATA" \
    build \
    "${SIGNING_OVERRIDES[@]}"
  app_path="$(find_app "$DERIVED_DATA")"
fi

if [[ -z "$app_path" ]]; then
  echo "error: FSBrowser.app was not produced" >&2
  exit 1
fi

echo "Packaging $app_path"
package_ipa "$app_path"

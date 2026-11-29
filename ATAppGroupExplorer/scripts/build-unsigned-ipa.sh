#!/usr/bin/env bash
# Build an unsigned iOS IPA for AltStore / SideStore.
#
# Uses the committed ATAppGroupExplorer.xcodeproj. If XcodeGen and a
# project.yml are both present, the spec is regenerated first; otherwise the
# committed project is the build input.
#
# The unsigned package is produced with CODE_SIGNING_ALLOWED=NO for a generic
# iOS device, then zipped as Payload/ATAppGroupExplorer.app. Clearing
# CODE_SIGN_ENTITLEMENTS applies only to this unsigned CI/local package so
# xcodebuild does not demand a provisioning profile. The entitlements file in
# the repo is unchanged and is what a real Team signing build uses.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

PROJECT="ATAppGroupExplorer.xcodeproj"
SCHEME="ATAppGroupExplorer"
APP_NAME="ATAppGroupExplorer.app"
CONFIGURATION="${CONFIGURATION:-Release}"
BUILD_DIR="$ROOT/build"
ARCHIVE_PATH="$BUILD_DIR/ATAppGroupExplorer.xcarchive"
DERIVED_DATA="$BUILD_DIR/DerivedData"
IPA_PATH="$BUILD_DIR/ATAppGroupExplorer-unsigned.ipa"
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

if command -v xcodegen >/dev/null 2>&1 && [[ -f "$ROOT/project.yml" ]]; then
  echo "Generating Xcode project with $(xcodegen --version)"
  xcodegen generate --spec "$ROOT/project.yml"
else
  echo "Using the committed $PROJECT"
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
  rm -rf "$STAGING/Payload/$APP_NAME"
  cp -R "$app_path" "$STAGING/Payload/$APP_NAME"
  rm -rf "$STAGING/Payload/$APP_NAME/_CodeSignature"
  rm -f "$STAGING/Payload/$APP_NAME/embedded.mobileprovision"
  if command -v xattr >/dev/null 2>&1; then
    xattr -cr "$STAGING/Payload/$APP_NAME" || true
  fi
  (
    cd "$STAGING"
    zip -r -y -q "$IPA_PATH" Payload
  )
  rm -rf "$STAGING"
  echo "Unsigned IPA: $IPA_PATH"
  unzip -l "$IPA_PATH" | head -n 30 || true
}

find_app() {
  local root="$1"
  local found=""
  local candidate
  while IFS= read -r candidate; do
    found="$candidate"
    break
  done < <(find "$root" -type d -name "$APP_NAME" 2>/dev/null || true)
  printf "%s" "$found"
}

echo "Archiving $SCHEME ($CONFIGURATION) for generic/platform=iOS with CODE_SIGNING_ALLOWED=NO"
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
  echo "Archive did not produce $APP_NAME (exit $archive_status)."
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
  echo "error: $APP_NAME was not produced" >&2
  exit 1
fi

echo "Packaging $app_path"
package_ipa "$app_path"

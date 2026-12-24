#!/usr/bin/env bash
#
# Archive Swiftfin for Apple TV and upload it to TestFlight.
#
# Usage: scripts/testflight-upload.sh [--archive-only]
#
# Required env (unless --archive-only is used with ASC_LATEST_BUILD_NUMBER):
#   ASC_KEY_ID          App Store Connect API key ID
#   ASC_ISSUER_ID       App Store Connect issuer ID
#   ASC_KEY_P8_BASE64   the AuthKey .p8 file, base64-encoded on one line
#
# Optional env:
#   BUILD_DIR                  build output (default: build)
#   LOG_DIR                    where xcodebuild logs go (default: build/logs)
#   ASC_LATEST_BUILD_NUMBER    --archive-only only: skip the App Store Connect
#                              query and archive as this number plus one
#
# The build number is one higher than the latest build App Store Connect has.
# Shell tracing stays off so secrets are never echoed.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

PROJECT="Swiftfin.xcodeproj"
SCHEME="Swiftfin tvOS"
TEAM_ID="R35MH2L54T"
BUNDLE_ID="com.colemanoei.swiftfin"
EXPORT_OPTIONS="scripts/ExportOptions.plist"
CI_XCCONFIG="XcodeConfig/CI.xcconfig"
BUILD_DIR="${BUILD_DIR:-build}"
LOG_DIR="${LOG_DIR:-$BUILD_DIR/logs}"
ARCHIVE_PATH="$BUILD_DIR/Swiftfin.xcarchive"
EXPORT_PATH="$BUILD_DIR/export"

ARCHIVE_ONLY=0
case "${1:-}" in
  "") ;;
  --archive-only) ARCHIVE_ONLY=1 ;;
  *) echo "usage: $0 [--archive-only]" >&2; exit 2 ;;
esac

log() { echo "==> $*"; }

KEY_DIR=""
WROTE_XCCONFIG=0
cleanup() {
  if [ -n "$KEY_DIR" ] && [ -d "$KEY_DIR" ]; then
    rm -rf "$KEY_DIR"
  fi
  if [ "$WROTE_XCCONFIG" -eq 1 ]; then
    rm -f "$CI_XCCONFIG"
  fi
}
trap cleanup EXIT

# --- Validate inputs before any build step ---------------------------------

USE_QUERY=1
if [ "$ARCHIVE_ONLY" -eq 1 ] && [ -n "${ASC_LATEST_BUILD_NUMBER:-}" ]; then
  USE_QUERY=0
  case "$ASC_LATEST_BUILD_NUMBER" in
    ''|*[!0-9]*) echo "ASC_LATEST_BUILD_NUMBER must be a whole number" >&2; exit 2 ;;
  esac
fi

HAVE_KEY=0
if [ "$USE_QUERY" -eq 1 ] || [ "$ARCHIVE_ONLY" -eq 0 ]; then
  : "${ASC_KEY_ID:?ASC_KEY_ID is not set}"
  : "${ASC_ISSUER_ID:?ASC_ISSUER_ID is not set}"
  : "${ASC_KEY_P8_BASE64:?ASC_KEY_P8_BASE64 is not set}"
  HAVE_KEY=1
elif [ -n "${ASC_KEY_ID:-}" ] && [ -n "${ASC_ISSUER_ID:-}" ] && [ -n "${ASC_KEY_P8_BASE64:-}" ]; then
  HAVE_KEY=1
fi

# --- Decode the API key into a private temp file ---------------------------

KEY_PATH=""
if [ "$HAVE_KEY" -eq 1 ]; then
  KEY_DIR="$(mktemp -d "${TMPDIR:-/tmp}/swiftfin-asc.XXXXXX")"
  KEY_PATH="$KEY_DIR/AuthKey_${ASC_KEY_ID}.p8"
  if ! (umask 077 && printf '%s' "$ASC_KEY_P8_BASE64" | base64 --decode > "$KEY_PATH") 2>/dev/null; then
    echo "ASC_KEY_P8_BASE64 is not valid base64" >&2
    exit 2
  fi
  if ! grep -q "BEGIN PRIVATE KEY" "$KEY_PATH"; then
    echo "ASC_KEY_P8_BASE64 does not decode to a .p8 private key" >&2
    exit 2
  fi
  unset ASC_KEY_P8_BASE64
fi

# --- Sign as this fork's app ------------------------------------------------
# Shared.xcconfig includes CI.xcconfig when it exists. It is removed afterwards
# so local builds keep their own settings.

if [ -e "$CI_XCCONFIG" ]; then
  echo "$CI_XCCONFIG already exists; delete it and run again" >&2
  exit 2
fi
printf 'DEVELOPMENT_TEAM = %s\nPRODUCT_BUNDLE_IDENTIFIER = %s\n' "$TEAM_ID" "$BUNDLE_ID" > "$CI_XCCONFIG"
WROTE_XCCONFIG=1

mkdir -p "$LOG_DIR"
rm -rf "$ARCHIVE_PATH" "$EXPORT_PATH"

AUTH_ARGS=()
if [ "$HAVE_KEY" -eq 1 ]; then
  AUTH_ARGS=(
    -allowProvisioningUpdates
    -authenticationKeyPath "$KEY_PATH"
    -authenticationKeyID "$ASC_KEY_ID"
    -authenticationKeyIssuerID "$ASC_ISSUER_ID"
  )
fi

# --- Resolve packages -------------------------------------------------------

log "Resolving Swift packages"
xcodebuild -resolvePackageDependencies \
  -project "$PROJECT" -scheme "$SCHEME" \
  -onlyUsePackageVersionsFromResolvedFile 2>&1 | tee "$LOG_DIR/resolve.log"

# --- Pick the build number --------------------------------------------------

if [ "$USE_QUERY" -eq 1 ]; then
  log "Querying App Store Connect for the latest build number"
  LATEST="$(ruby scripts/asc_latest_build_number.rb "$BUNDLE_ID" "$KEY_PATH")"
else
  LATEST="$ASC_LATEST_BUILD_NUMBER"
fi
BUILD_NUMBER=$((10#$LATEST + 1))
log "Latest build is $LATEST; archiving build $BUILD_NUMBER"

# --- Archive ----------------------------------------------------------------

SIGN_ARGS=("${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"}")
if [ "$HAVE_KEY" -eq 0 ]; then
  log "No API key set: archiving unsigned (verification only, cannot be uploaded)"
  SIGN_ARGS=(CODE_SIGNING_ALLOWED=NO)
fi

# -skipMacroValidation: there is nobody on a runner to trust the packages' Swift
# macros. Package versions are pinned by Package.resolved.
xcodebuild archive \
  -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
  -destination 'generic/platform=tvOS' \
  -archivePath "$ARCHIVE_PATH" \
  -onlyUsePackageVersionsFromResolvedFile \
  -skipMacroValidation \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  "${SIGN_ARGS[@]}" 2>&1 | tee "$LOG_DIR/archive.log"

if [ "$ARCHIVE_ONLY" -eq 1 ]; then
  log "Archive-only: built $ARCHIVE_PATH as build $BUILD_NUMBER, nothing uploaded"
  exit 0
fi

# --- Export and upload ------------------------------------------------------
# ExportOptions.plist sets destination=upload, so this signs for distribution
# and uploads in one command.

log "Exporting and uploading build $BUILD_NUMBER to App Store Connect"
xcodebuild -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportOptionsPlist "$EXPORT_OPTIONS" \
  -exportPath "$EXPORT_PATH" \
  "${AUTH_ARGS[@]}" 2>&1 | tee "$LOG_DIR/export.log"

log "Uploaded build $BUILD_NUMBER. It appears in TestFlight after Apple finishes processing."

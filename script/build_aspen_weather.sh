#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="AspenWeather"
DISPLAY_NAME="Aspen Weather"
BUNDLE_ID="com.aspen.weather"
MIN_SYSTEM_VERSION="13.0"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$DISPLAY_NAME.app"
CANONICAL_APP="$HOME/Applications/$DISPLAY_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
APP_BINARY="$APP_MACOS/$APP_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"
APP_ICON="$ROOT_DIR/Assets/AppIcon.icns"
FALLBACK_ICON="$ROOT_DIR/Assets/AppIcon.icns"
SWIFT_JOBS="${ASPEN_WEATHER_SWIFT_JOBS:-1}"
SWIFT_SCRATCH_PATH="${ASPEN_WEATHER_SWIFT_SCRATCH_PATH:-${TMPDIR:-/tmp}/aspen-weather-build/main}"

case "$MODE" in
  --weather|weather|--aspen-weather|aspen-weather)
    MODE="run"
    ;;
  --verify-weather|verify-weather)
    MODE="verify"
    ;;
  --build-weather|build-weather|--weather-build|weather-build)
    MODE="build"
    ;;
  --weather-logs|weather-logs)
    MODE="logs"
    ;;
  --weather-telemetry|weather-telemetry)
    MODE="telemetry"
    ;;
esac

xml_escape() {
  printf '%s' "$1" | sed \
    -e 's/&/\&amp;/g' \
    -e 's/</\&lt;/g' \
    -e 's/>/\&gt;/g' \
    -e 's/"/\&quot;/g' \
    -e "s/'/\&apos;/g"
}

ROOT_DIR_XML="$(xml_escape "$ROOT_DIR")"

build_binary() {
  mkdir -p "$(dirname "$SWIFT_SCRATCH_PATH")"
  echo "Using Swift package root: $ROOT_DIR"
  echo "Using Swift scratch path: $SWIFT_SCRATCH_PATH"
  swift build \
    --package-path "$ROOT_DIR" \
    --product "$APP_NAME" \
    --scratch-path "$SWIFT_SCRATCH_PATH" \
    --disable-index-store \
    --jobs "$SWIFT_JOBS"
}

locate_binary() {
  {
    find "$SWIFT_SCRATCH_PATH" -path "*/debug/$APP_NAME" -type f -perm -111 -print 2>/dev/null || true
    find "$ROOT_DIR/.build" -path "*/debug/$APP_NAME" -type f -perm -111 -print 2>/dev/null || true
  } | awk '!seen[$0]++' | head -1
}

write_info_plist() {
  cat >"$INFO_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleName</key>
  <string>$DISPLAY_NAME</string>
  <key>CFBundleDisplayName</key>
  <string>$DISPLAY_NAME</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIconName</key>
  <string>AppIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleURLTypes</key>
  <array>
    <dict>
      <key>CFBundleURLName</key>
      <string>Aspen Weather Deep Links</string>
      <key>CFBundleURLSchemes</key>
      <array>
        <string>app</string>
      </array>
    </dict>
  </array>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSLocationWhenInUseUsageDescription</key>
  <string>Aspen Weather uses your location only when you choose current-location weather.</string>
  <key>NSLocationUsageDescription</key>
  <string>Aspen Weather uses your location only when you choose current-location weather.</string>
  <key>LSEnvironment</key>
  <dict>
    <key>ASPEN_WEATHER_ROOT</key>
    <string>$ROOT_DIR_XML</string>
  </dict>
</dict>
</plist>
PLIST
}

stage_app() {
  local build_binary_path="$1"
  rm -rf "$APP_BUNDLE"
  mkdir -p "$APP_MACOS" "$APP_RESOURCES"
  cp "$build_binary_path" "$APP_BINARY"
  chmod +x "$APP_BINARY"
  if [[ -f "$APP_ICON" ]]; then
    cp "$APP_ICON" "$APP_RESOURCES/AppIcon.icns"
  elif [[ -f "$FALLBACK_ICON" ]]; then
    cp "$FALLBACK_ICON" "$APP_RESOURCES/AppIcon.icns"
  fi
  write_info_plist
  /usr/bin/xattr -cr "$APP_BUNDLE" 2>/dev/null || true
  /usr/bin/codesign --force --deep --sign - --identifier "$BUNDLE_ID" "$APP_BUNDLE" >/dev/null 2>&1 || true
}

build_app() {
  build_binary
  local binary_path
  binary_path="$(locate_binary)"
  if [[ -z "$binary_path" ]]; then
    echo "Could not locate built binary for $APP_NAME under $SWIFT_SCRATCH_PATH or $ROOT_DIR/.build." >&2
    exit 1
  fi
  stage_app "$binary_path"
}

install_app() {
  build_app
  mkdir -p "$HOME/Applications"
  rm -rf "$CANONICAL_APP"
  cp -R "$APP_BUNDLE" "$CANONICAL_APP"
  /usr/bin/xattr -cr "$CANONICAL_APP" 2>/dev/null || true
  /usr/bin/codesign --force --deep --sign - --identifier "$BUNDLE_ID" "$CANONICAL_APP" >/dev/null 2>&1 || true
  local lsregister="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
  if [[ -x "$lsregister" ]]; then
    "$lsregister" -f "$CANONICAL_APP" >/dev/null 2>&1 || true
  fi
  echo "$CANONICAL_APP"
}

open_app() {
  install_app >/dev/null
  pkill -x "$APP_NAME" >/dev/null 2>&1 || true
  ASPEN_WEATHER_ROOT="$ROOT_DIR" /usr/bin/open "$CANONICAL_APP"
}

verify_app() {
  open_app
  for _ in {1..32}; do
    if pgrep -x "$APP_NAME" >/dev/null; then
      echo "$CANONICAL_APP"
      exit 0
    fi
    if /usr/bin/osascript -e "tell application \"System Events\" to count (processes where bundle identifier is \"$BUNDLE_ID\")" 2>/dev/null | grep -q '^[1-9]'; then
      echo "$CANONICAL_APP"
      exit 0
    fi
    sleep 0.25
  done
  echo "$DISPLAY_NAME did not stay running after launch." >&2
  exit 1
}

case "$MODE" in
  run)
    open_app
    ;;
  install)
    install_app
    ;;
  build|--build-only|build-only)
    build_app
    echo "$APP_BUNDLE"
    ;;
  verify|--verify)
    verify_app
    ;;
  logs|--logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
    ;;
  telemetry|--telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  *)
    echo "usage: $0 [run|install|build|verify|logs|telemetry]" >&2
    exit 2
    ;;
esac

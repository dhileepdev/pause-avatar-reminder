#!/usr/bin/env bash
set -euo pipefail

# Builds distributable macOS artifacts:
#   macos/dist/Pause.app
#   macos/dist/Pause-<VERSION>.dmg   (drag-to-Applications installer)
#   macos/dist/Pause-<VERSION>.pkg   (standard macOS Installer package)
#
# Optional environment variables:
#   VERSION="1.0.0"
#   BUNDLE_ID="app.pause.reminder"
#   CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"  (defaults to ad-hoc "-")
#   INSTALLER_IDENTITY="Developer ID Installer: Your Name (TEAMID)"   (optional, signs .pkg)

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: build-package.sh must be run on macOS (found $(uname -s))." >&2
  echo "Tip: Push this repo to GitHub and run the 'Build macOS Package' workflow on macos-latest." >&2
  exit 1
fi

for tool in swiftc sips iconutil hdiutil pkgbuild codesign; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "Error: missing required macOS tool '$tool'. Run: xcode-select --install" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="Pause"
VERSION="${VERSION:-1.0.0}"
BUNDLE_ID="${BUNDLE_ID:-app.pause.reminder}"
CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
INSTALLER_IDENTITY="${INSTALLER_IDENTITY:-}"

OUT_DIR="${SCRIPT_DIR}/dist"
STAGE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pause-build.XXXXXX")"
trap 'rm -rf "${STAGE_DIR}"' EXIT

APP_BUNDLE="${OUT_DIR}/${APP_NAME}.app"
DMG_PATH="${OUT_DIR}/${APP_NAME}-${VERSION}.dmg"
PKG_PATH="${OUT_DIR}/${APP_NAME}-${VERSION}.pkg"

rm -rf "${OUT_DIR}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"

echo "[1/5] Compiling ${APP_NAME} binary..."
ARM_BIN="${STAGE_DIR}/${APP_NAME}-arm64"
X64_BIN="${STAGE_DIR}/${APP_NAME}-x86_64"
FINAL_BIN="${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

if swiftc -O -target arm64-apple-macos12.0 "${SCRIPT_DIR}/PauseMenuBar.swift" -o "${ARM_BIN}" -framework AppKit -framework SwiftUI 2>/dev/null \
  && swiftc -O -target x86_64-apple-macos12.0 "${SCRIPT_DIR}/PauseMenuBar.swift" -o "${X64_BIN}" -framework AppKit -framework SwiftUI 2>/dev/null; then
  lipo -create "${ARM_BIN}" "${X64_BIN}" -output "${FINAL_BIN}"
  echo "      Built universal binary (arm64 + x86_64)."
else
  swiftc -O "${SCRIPT_DIR}/PauseMenuBar.swift" -o "${FINAL_BIN}" -framework AppKit -framework SwiftUI
  echo "      Built native binary ($(uname -m))."
fi
chmod +x "${FINAL_BIN}"

echo "[2/5] Bundling Info.plist, avatar, and AppIcon.icns..."
cp "${SCRIPT_DIR}/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "${APP_BUNDLE}/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier ${BUNDLE_ID}" "${APP_BUNDLE}/Contents/Info.plist"

AVATAR_SRC=""
if [[ -f "${SCRIPT_DIR}/avatar.png" ]]; then
  AVATAR_SRC="${SCRIPT_DIR}/avatar.png"
  cp "${AVATAR_SRC}" "${APP_BUNDLE}/Contents/Resources/avatar.png"
elif [[ -f "${SCRIPT_DIR}/avatar.webp" ]]; then
  AVATAR_SRC="${SCRIPT_DIR}/avatar.webp"
  cp "${AVATAR_SRC}" "${APP_BUNDLE}/Contents/Resources/avatar.webp"
fi

COPIED_COSTUMES=0
for costume_file in "${SCRIPT_DIR}"/avatar-*.png "${SCRIPT_DIR}"/avatar-*.webp; do
  if [[ -f "${costume_file}" ]]; then
    cp "${costume_file}" "${APP_BUNDLE}/Contents/Resources/$(basename "${costume_file}")"
    COPIED_COSTUMES=$((COPIED_COSTUMES + 1))
  fi
done
echo "      Bundled ${COPIED_COSTUMES} costume avatar cutout(s)."

if [[ -n "${AVATAR_SRC}" ]]; then
  ICONSET_DIR="${STAGE_DIR}/AppIcon.iconset"
  mkdir -p "${ICONSET_DIR}"
  BASE_PNG="${STAGE_DIR}/icon_base.png"
  sips -s format png -z 1024 1024 "${AVATAR_SRC}" --out "${BASE_PNG}" >/dev/null
  for sz in 16 32 128 256 512; do
    sips -z "${sz}" "${sz}" "${BASE_PNG}" --out "${ICONSET_DIR}/icon_${sz}x${sz}.png" >/dev/null
    sz2=$((sz * 2))
    sips -z "${sz2}" "${sz2}" "${BASE_PNG}" --out "${ICONSET_DIR}/icon_${sz}x${sz}@2x.png" >/dev/null
  done
  iconutil -c icns "${ICONSET_DIR}" -o "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
fi

echo "[3/5] Signing ${APP_NAME}.app (${CODESIGN_IDENTITY})..."
if [[ "${CODESIGN_IDENTITY}" == "-" ]]; then
  codesign --force --deep --sign - "${APP_BUNDLE}"
else
  codesign --force --deep --options runtime --timestamp --sign "${CODESIGN_IDENTITY}" "${APP_BUNDLE}"
fi

echo "[4/5] Building ${DMG_PATH}..."
DMG_STAGE="${STAGE_DIR}/dmg"
mkdir -p "${DMG_STAGE}"
cp -R "${APP_BUNDLE}" "${DMG_STAGE}/${APP_NAME}.app"
ln -s /Applications "${DMG_STAGE}/Applications"
hdiutil create -volname "${APP_NAME}" -srcfolder "${DMG_STAGE}" -ov -format UDZO "${DMG_PATH}" >/dev/null

echo "[5/5] Building ${PKG_PATH}..."
PKG_ROOT="${STAGE_DIR}/pkg-root"
mkdir -p "${PKG_ROOT}/Applications"
cp -R "${APP_BUNDLE}" "${PKG_ROOT}/Applications/${APP_NAME}.app"

PKG_ARGS=(
  --root "${PKG_ROOT}"
  --identifier "${BUNDLE_ID}"
  --version "${VERSION}"
  --install-location "/"
)
if [[ -n "${INSTALLER_IDENTITY}" ]]; then
  PKG_ARGS+=(--sign "${INSTALLER_IDENTITY}")
fi
pkgbuild "${PKG_ARGS[@]}" "${PKG_PATH}" >/dev/null

echo ""
echo "Done. Distributable outputs:"
ls -lh "${OUT_DIR}"
if [[ "${CODESIGN_IDENTITY}" == "-" ]]; then
  echo ""
  echo "Note: Ad-hoc signed build. On another Mac, Gatekeeper may warn on first open."
  echo "Right-click Pause.app -> Open once, or sign/notarize with a Developer ID certificate."
fi

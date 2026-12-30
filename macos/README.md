# Pause — Distributable macOS Menu Bar Package

A browser page (`index.html`) cannot pin itself to the macOS top menu bar or run silently with no window open. This folder packages the native Swift menu-bar version of **Pause** (`LSUIElement` — no Dock icon, runs in the background across all Spaces, pops only your transparent miniature avatar + speech bubble) into standard macOS distributables:

- **`Pause.app`** — Universal macOS app bundle (`arm64` + `x86_64`, macOS 12.0+) with bundled `AppIcon.icns` and `avatar.png`
- **`Pause-1.0.0.dmg`** — Drag-to-Applications disk image
- **`Pause-1.0.0.pkg`** — Standard macOS Installer package (installs to `/Applications/Pause.app`)

## Option 1: Build automatically on GitHub Actions (recommended, no Mac required)

1. Push this repository to GitHub.
2. Open **Actions → Build macOS Package → Run workflow** (or push a tag like `v1.0.0`).
3. Download **`Pause-macOS-1.0.0`** from the workflow artifacts (or GitHub Release on tag push). It contains `Pause-1.0.0.dmg`, `Pause-1.0.0.pkg`, `Pause-1.0.0.app.zip`, and `SHA256SUMS.txt`.

## Option 2: Build locally on a Mac

Requires Xcode Command Line Tools (`xcode-select --install`). From this repo root:

```bash
chmod +x macos/build-package.sh
./macos/build-package.sh
```

Outputs are written to `macos/dist/`.

### Signing & Notarization for Public Distribution

Without an Apple Developer certificate, builds are **ad-hoc signed** (`-`). On another Mac, Gatekeeper may show an "unidentified developer" warning on first open (right-click **Pause.app → Open** once to allow).

To sign properly with your Developer ID certificates:

```bash
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
INSTALLER_IDENTITY="Developer ID Installer: Your Name (TEAMID)" \
./macos/build-package.sh
```

Then notarize and staple with `xcrun notarytool submit ... --wait` and `xcrun stapler staple`.

## Install & Uninstall

- **`.dmg`:** Double-click `Pause-1.0.0.dmg`, drag **Pause** into **Applications**, and open it.
- **`.pkg`:** Double-click `Pause-1.0.0.pkg` and follow the macOS Installer prompts.
- **Uninstall:** Run `./macos/uninstall.sh` (add `--reset-data` to clear saved counts and preferences).

## Note on Verification

These packaging scripts and Swift sources were authored in a Linux container where `swiftc`, `sips`, `iconutil`, `hdiutil`, `pkgbuild`, and `codesign` are unavailable. They have **not** been compiled or executed on macOS here—run the GitHub Actions workflow (`macos-latest`) or `./macos/build-package.sh` on a Mac to produce and verify the final binaries.

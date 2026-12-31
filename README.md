<p align="center">
  <img src="./assets/pause-logo.png" alt="Pause logo" width="112" height="112" />
</p>

<h1 align="center">Pause</h1>

<p align="center">
  Calm 20-20-20 screen breaks, hydration reminders, and a native macOS menu bar companion — with zero dimmed screens and local-only storage.
</p>

<p align="center">
  <img src="./assets/pause-hero.jpg" alt="Sunlit minimalist workspace with laptop and glass of water" width="100%" />
</p>

## What's included

- **Single-file web app (`index.html`)** — Zero external runtime requests; stores timers, goals, streaks, and custom avatars in browser `localStorage`.
- **Floating companion avatar** — Non-blocking corner avatar and speech bubble requiring eye-break acknowledgement before the next countdown begins.
- **Focus profiles & custom presets** — Built-in presets (`Balanced`, `Coding`, `Writing`, `Design`, `Reading`) plus up to 12 saved custom timer presets in Settings.
- **Meeting-aware snooze** — Explicit **In a meeting** toggle (and `⌘M` on macOS) to defer reminders quietly without skip penalties.
- **Native macOS menu bar app (`macos/PauseMenuBar.swift`)** — macOS 12+ Swift companion with sleep/lock auto-pause, launch-at-login toggle, and automated `.dmg` / `.pkg` / `.app.zip` builds via GitHub Actions.
- **Landing page with downloads & views tracking (`docs/`)** — Responsive GitHub Pages showcase backed by real GitHub Release download totals and traffic views.

## Downloads & Views Tracking Setup

This repository ships with two GitHub Actions workflows so you can publish real release downloads and repository views without exposing tokens in the browser:

1. **Enable GitHub Pages**
   - In GitHub, open **Settings → Pages → Build and deployment → Source** and choose **GitHub Actions**.
   - `.github/workflows/pages.yml` automatically publishes `docs/` (landing page + assets) and copies `index.html` as `app.html`.
2. **Sync real Downloads & Views**
   - `.github/workflows/update-stats.yml` runs every 6 hours (and on every release/manual dispatch) to fetch live release asset download totals, stars, forks, and optional 14-day traffic views into `docs/data/stats.json`.
   - To include **14-day traffic views**, add a repository secret named `STATS_GITHUB_TOKEN` (fine-grained token with **Administration: Read** permission for this repository).
3. **Optional README Badges**
   Replace `<OWNER>/<REPO>` with your actual GitHub slug once pushed:

   ```markdown
   ![GitHub all releases](https://img.shields.io/github/downloads/<OWNER>/<REPO>/total?style=flat-square&color=0071e3)
   ![GitHub release](https://img.shields.io/github/v/release/<OWNER>/<REPO>?style=flat-square)
   ![GitHub stars](https://img.shields.io/github/stars/<OWNER>/<REPO>?style=flat-square)
   ```

## Build macOS Companion

Tag a release as `v1.0.0` to trigger `.github/workflows/build-macos.yml` and attach `.dmg`, `.pkg`, `.app.zip`, and `SHA256SUMS.txt` to the GitHub Release, or compile locally:

```bash
swiftc -O macos/PauseMenuBar.swift -o PauseMenuBar -framework AppKit -framework SwiftUI
```

See [`macos/README.md`](./macos/README.md) for packaging and uninstall details.

## Privacy

Timers, focus profiles, custom presets, streaks, water logs, and uploaded avatar images stay strictly inside your browser's `localStorage` (or macOS `UserDefaults`). The landing page only contacts `api.github.com` when looking up a repository's public release statistics.

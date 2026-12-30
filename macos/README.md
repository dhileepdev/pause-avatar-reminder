# Pause — Native macOS Menu Bar App

A browser page (`index.html`) cannot pin itself to the macOS top menu bar or run silently with no window open. This folder contains a tiny native Swift menu-bar version that uses your generated miniature avatar (`avatar.png`) directly:

- Lives strictly in the **macOS top menu bar** (`NSStatusBar`, no Dock icon, no window).
- Shows live countdowns and today's counts in the menu bar dropdown.
- When a reminder fires, pops **only** your transparent miniature avatar + speech bubble from the right edge of your active screen (`NSPanel` with `.nonactivatingPanel`, `.floating`, `.canJoinAllSpaces`, `.fullScreenAuxiliary`) — no dimming, no overlay screen, no focus stealing.

## Build & Run on macOS

Requires Xcode Command Line Tools (`xcode-select --install`). From this `macos/` folder:

```bash
swiftc -O PauseMenuBar.swift -o PauseMenuBar -framework AppKit -framework SwiftUI
./PauseMenuBar
```

Keep `avatar.png` in the same folder as the `PauseMenuBar` binary so it loads your custom miniature avatar automatically.

## Note on Verification

`PauseMenuBar.swift` was written in a Linux container where `swiftc`/AppKit are unavailable, so it has **not** been compiled or executed here. Build it once on macOS with the command above to verify with your installed Xcode SDK version.

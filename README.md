# MacDefrag

A macOS screen saver that recreates the nostalgic DOS-era disk defragmentation experience — complete with a classic blue color scheme, animated cluster map, and real-time status output.

![Preview](MacDefrag_Preview.jpg)

---

It does not make your SSD faster. It does not fix your filesystem. It does not improve your productivity.

What it does do is fill your screen with a lovingly fake retro defrag display: blue DOS-style colors, animated disk clusters, progress bars, status text, and the comforting illusion that your computer is doing something extremely technical and important.

Perfect for retro-PC fans, old-school nerds, or anyone who thinks “watching colored blocks move around” counts as entertainment.

## Features

- **4-phase animation loop** — Scan → Analyze → Defrag → Complete, then seamlessly restarts
- **80 × 35 cluster grid** with a procedurally generated fragmentation pattern using multi-frequency sine waves
- **8 distinct block states**, each with its own DOS-palette color:

  | Color | State |
  |---|---|
  | Bright cyan | Optimized (defragmented) |
  | Light gray | Used (not yet moved) |
  | Teal | System / kernel file |
  | Dark red | Bad sector |
  | Bright red | Read head active |
  | Bright yellow | Write head active |
  | Dim blue | Source cluster after move |
  | Dark blue | Free space |

- **Live status line** with scrolling cluster address counter and elapsed time
- **Progress bar** with percentage readout
- **Monospace aesthetic** using Menlo throughout
- **Preview image** shown in the macOS screen saver picker

---

## Requirements

- macOS 26 or later
- Xcode 26 or later (only to build from source)

---

## Installation

### Option A — Download release

Download [`MacDefrag.saver.zip`](../../releases/latest/download/MacDefrag.saver.zip) from the [Releases](../../releases) page, unzip it and double-click `MacDefrag.saver`. macOS asks whether to install the screen saver — click **Install**.

The release is signed with a Developer ID certificate and notarized by Apple, so macOS installs it without the “unidentified developer” warning — also offline.

> **Note:** Version 0.5 uses the bundle identifier `de.johannesehrlich.MacDefrag`. If you used an older build, choose your theme and sound settings once again.

### Option B — Build from source

1. Open `MacDefrag.xcodeproj` in Xcode
2. Choose **Product → Build** (`⌘B`)
3. Choose **Product → Show Build Folder in Finder**, open `Products/Debug` and double-click `MacDefrag.saver`
4. Click **Install** when macOS asks

After installation, open **System Settings → Screen Saver** and select **MacDefrag**.

---

## Project Structure

```
MacDefrag/
├── MacDefrag.xcodeproj
├── scripts/
│   ├── notarize.sh         # Build, sign, notarize and staple a release ZIP
│   ├── notarize.conf       # Apple ID and team ID for notarize.sh (no secrets)
│   ├── preview.sh          # Smoke test: Gatekeeper check + render every theme to PNG
│   └── preview/            # Small host program used by preview.sh
└── MacDefrag/
    ├── MacDefragView.h     # ScreenSaverView subclass interface
    ├── MacDefragView.m     # All animation logic and drawing
    ├── MacDefrag.jpg       # Photo of the screen saver in action
    ├── thumbnail.png       # Picker thumbnail (90 × 58)
    └── thumbnail@2x.png    # Picker thumbnail, Retina (180 × 116)
```

---

## Publishing a release

Requires the “Developer ID Application” certificate of team `28AS78GU5K` in the login keychain and an app-specific password for the Apple ID in `scripts/notarize.conf`.

1. Set the new version in Xcode (target **MacDefrag → General → Version**, `MARKETING_VERSION`).
2. Run `scripts/notarize.sh`. Credentials come from the notarytool keychain profile named in `notarize.conf` (create it once with `xcrun notarytool store-credentials`), otherwise from the environment variable `NOTARY_PASSWORD` or the keychain item named in `notarize.conf` — the password is never stored in the repository.
   The script builds for Apple silicon and Intel, signs with hardened runtime, submits to Apple, staples the ticket and writes `build/release/MacDefrag.saver.zip`.
3. Run `scripts/preview.sh`. It unpacks the ZIP like a download, checks that Gatekeeper accepts it as notarized, loads the screen saver and writes a snapshot of every theme (preview and full screen) to `build/preview/`. Nothing is installed and no sound plays. Look at the images.
4. On GitHub create a release with the tag `v<version>` (e.g. `v0.5`) and attach `build/release/MacDefrag.saver.zip` under exactly that name, so the download link above keeps working.

---

## License

MIT — see [LICENSE](LICENSE) for details.

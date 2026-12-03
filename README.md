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

Download `MacDefrag.saver.zip` from the [Releases](../../releases) page, unzip it and double-click `MacDefrag.saver`. macOS asks whether to install the screen saver — click **Install**.

> **Note:** The current download is the older release with the classic blue DOS look only. The source code in this repository is newer (switchable themes, sounds, settings sheet); a matching release will follow.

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
└── MacDefrag/
    ├── MacDefragView.h     # ScreenSaverView subclass interface
    ├── MacDefragView.m     # All animation logic and drawing
    ├── MacDefrag.jpg       # Photo of the screen saver in action
    ├── thumbnail.png       # Picker thumbnail (90 × 58)
    └── thumbnail@2x.png    # Picker thumbnail, Retina (180 × 116)
```

---

## License

MIT — see [LICENSE](LICENSE) for details.

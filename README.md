# MacDefrag

A macOS screen saver that recreates the nostalgic disk-defragmentation experience of several classic operating systems — animated cluster map, real-time status output, switchable retro themes, and optional procedurally-synthesised hard-disk sounds.

![Preview](MacDefrag/MacDefrag.jpg)

**[⬇ Download the latest version](https://github.com/WombatFirst220/MacDefrag/releases/latest/download/MacDefrag.saver.zip)** · [How to install](#installation) · [Troubleshooting](#troubleshooting)

---

It does not make your SSD faster. It does not fix your filesystem. It does not improve your productivity.

What it does do is fill your screen with a lovingly fake retro defrag display: blue DOS-style colors, animated disk clusters, progress bars, status text, and the comforting illusion that your computer is doing something extremely technical and important.

Perfect for retro-PC fans, old-school nerds, or anyone who thinks “watching colored blocks move around” counts as entertainment.

![MacDefrag running on a desk monitor](MacDefrag_Preview.jpg)

---

## Features

- **4-phase animation loop** — Scan → Analyze → Defrag → Complete, then seamlessly restarts
- **80 × 35 cluster grid** with a procedurally generated fragmentation pattern using multi-frequency sine waves
- **Five switchable OS themes**, each with period-correct chrome and palette:

  | Theme | Look |
  |---|---|
  | **MS-DOS (DEFRAG)** | Authentic *text-mode* console: a large cluster map drawn with `█ ▓ · r W B` glyphs on the left, a **Status** box (cluster, % complete, elapsed, total) and a **Legend** box stacked on the right, a top menu bar (`Optimize / Method / Drive / Configure`) and a bottom key-hint bar — all in double-line box-drawing borders on CGA blue |
  | **Windows 9x** | Teal desktop with a **taskbar** (Start button + four-colour flag, app button, clock), a 3D-beveled gray window with a navy gradient title bar and ✕/□/– buttons, sunken white cluster grid, a `Defragmenting Drive C — NN% Complete` label, a segmented blue progress bar, and Stop / Pause / Legend buttons (blue = contiguous, red = fragmented) |
  | **Classic Mac OS** | Top **menu bar** with a rainbow Apple logo (File / Edit / Disk / Special) and clock, a Platinum window with a pinstriped title bar, close/zoom/collapse boxes, drop shadow, Norton-Speed-Disk-style map, and a rounded **Stop** default button |
  | **OS/2 Warp** | GammaTech HPFS-Optimizer styling: a **WarpCenter** strip, beveled WPS-gray window with a system-menu icon and deep-blue title bar, blue/teal HPFS map, and Optimize / Analyze / Exit buttons |
  | **BeOS** | The signature yellow window tab, a **Deskbar** (blue *B* logo + clock) in the top-right corner, a teal desktop, and Defragment / Cancel buttons |

  A sixth option, **Random**, picks a fresh theme on every defrag cycle. All chrome (desktops, taskbar/menu bar/Deskbar, window buttons) is drawn procedurally — no copyrighted screenshots are bundled.

- **8 distinct block states** (Optimized / Used / System / Bad / Reading / Writing / Cleared / Free), re-mapped to each theme's palette. In the default MS-DOS theme each state has its own DOS-palette color:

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

- **Optional hard-disk sounds** — a continuous platter hum plus seek "ticks" and arm-sweep "chirps" synthesised in real time and timed to the read/write head movements (`AVAudioEngine`). Toggle and volume live in the settings sheet
- **BIOS boot screen** — when the screen saver starts, the MS-DOS, Windows 9x and OS/2 themes first show a short (≈ 3.5 s) made-up PC power-on screen: memory test counting up, drives being detected, "Press DEL to enter SETUP", and — with sounds on — a short speaker beep before the drive spins up. It appears once per start, never in the small System-Settings preview, and can be switched off. All names on it are invented
- **Live status line** with scrolling cluster address counter and elapsed time, plus a **progress bar** with percentage readout
- **Monospace aesthetic** using Menlo in the MS-DOS theme
- **Configuration sheet** — pick the theme, enable sounds, set the volume and switch the boot screen on or off; shows the installed version
- **Preview image** shown in the macOS screen saver picker

---

## Requirements

- macOS 26 Tahoe or later
- Xcode 26 or later (to build from source)

---

## Installation

No Xcode, no Terminal — just download and double-click.

1. **Download** the latest version: [**MacDefrag.saver.zip**](https://github.com/WombatFirst220/MacDefrag/releases/latest/download/MacDefrag.saver.zip)
   (or pick it from the [Releases page](https://github.com/WombatFirst220/MacDefrag/releases/latest) under **Assets**).
2. **Unzip** it: double-click `MacDefrag.saver.zip` in your *Downloads* folder. Safari usually does this for you — you then already see `MacDefrag.saver`.
3. **Double-click `MacDefrag.saver`.** macOS asks whether to install the screen saver for **this user only** or for **all users** of this Mac. Pick one and click **Install**.
   The release is signed and notarized by Apple, so there is no “unidentified developer” warning.
4. **Select it:** System Settings opens on its own (if not, open **Apple menu → System Settings**). Go to **Screen Saver** and click **MacDefrag** in the list.

That's it. To choose a theme or switch on the hard-disk sounds, see [Usage](#usage).

> **Note:** Version 0.5.0 uses the bundle identifier `de.johannesehrlich.MacDefrag`. If you used an older build, choose your theme and sound settings once again.

### Updating to a new version

Download and double-click the new version exactly as above. macOS asks whether to replace the installed one — click **Replace**. To check which version is installed, click **Options…** — the version number is shown at the top right of the settings sheet. If the old version still shows up afterwards, see [Troubleshooting](#after-an-update-the-old-version-keeps-running).

### Uninstalling

1. Open **System Settings → Screen Saver**.
2. Right-click (or Control-click) **MacDefrag** and choose **Delete “MacDefrag”**.

If that menu item is missing, delete the file by hand: in Finder choose **Go → Go to Folder…** and enter `~/Library/Screen Savers` (installed for you only) or `/Library/Screen Savers` (installed for all users), then move `MacDefrag.saver` to the Trash.

### Building from source

For developers. Requires Xcode 26 or later.

1. Open `MacDefrag.xcodeproj` in Xcode
2. Build with `⌘B`
3. In Xcode's **Report Navigator**, click the latest build and locate `MacDefrag.saver` in `DerivedData`, or run in Terminal:

```bash
open ~/Library/Developer/Xcode/DerivedData/MacDefrag-*/Build/Products/Debug/MacDefrag.saver
```

4. macOS prompts you to install the screen saver — click **Install**

---

## Usage

After [installation](#installation), open **System Settings → Screen Saver**, select **MacDefrag**, and enjoy.

Click **Options…** (the settings sheet) to:

- Choose a theme (MS-DOS, Windows 9x, Classic Mac OS, OS/2 Warp, BeOS, or Random)
- Enable **hard-disk sounds**
- Adjust the sound **volume**
- Switch the **boot screen** on or off (on by default; MS-DOS, Windows 9x and OS/2 only — with Random only when one of these comes up first)

Settings are stored via `ScreenSaverDefaults` and applied on the next cycle.

The animation runs through four phases automatically and loops indefinitely:

1. **Scan** — reveals the cluster map block by block while cycling through filesystem paths
2. **Analyze** — displays fragmentation statistics (blinking, classic style)
3. **Defrag** — animates read/write heads moving clusters into contiguous order
4. **Complete** — brief pause before the next cycle begins

---

## Troubleshooting

### MacDefrag doesn't appear in the screen saver list

**What happens:** You installed MacDefrag, but it isn't listed under **System Settings → Screen Saver**.

**What to do:**

1. **Check your macOS version.** MacDefrag needs **macOS 26 Tahoe or later**. Choose **Apple menu → About This Mac**. On an older macOS, the screen saver is not listed at all.
2. **Scroll down in the list.** Screen savers that don't come from Apple are listed further down, in the **Other** group.
3. **Check that the file is installed.** In Finder choose **Go → Go to Folder…** and enter `~/Library/Screen Savers` (installed for you only), then `/Library/Screen Savers` (installed for all users). `MacDefrag.saver` must be in one of them. If not, repeat the [installation](#installation).
4. **Quit System Settings and open it again.** System Settings only reads the list when it opens.
5. If it still isn't there, log out and back in.

### macOS blocks MacDefrag

**What happens:** macOS says MacDefrag “can't be opened because Apple cannot check it for malicious software”, that it comes from an “unidentified developer”, or that it “is damaged and can't be opened”.

**What to do:**

- **Use the official download.** The [release ZIP](https://github.com/WombatFirst220/MacDefrag/releases/latest/download/MacDefrag.saver.zip) is signed and notarized by Apple, so this warning should not appear. If it does, delete your copy, download it again from the [Releases page](https://github.com/WombatFirst220/MacDefrag/releases/latest) and install it as described under [Installation](#installation). Copies from other sources may have been altered.
- **For a copy you built yourself or got from someone else:**
  1. Double-click `MacDefrag.saver` once and close the warning with **Done**.
  2. Open **Apple menu → System Settings → Privacy & Security**.
  3. Scroll down to **Security**. Next to the message about `MacDefrag.saver`, click **Open Anyway** and confirm with your password or Touch ID.
  4. Double-click `MacDefrag.saver` again and click **Install**.

  The **Open Anyway** button is only shown for about an hour after the warning. If it's gone, double-click the file again.

### After an update the old version keeps running

**What happens:** You installed a new version, but the screen saver still looks like the old one, or changed settings (theme, sounds, volume) don't take effect.

**Why:** macOS keeps the screen saver loaded in a background process called `legacyScreenSaver`, even after System Settings is closed. The new version is only used once that process starts again.

**What to do:**

1. Quit System Settings.
2. Open **Activity Monitor** (in *Applications → Utilities*, or search for it with Spotlight, `⌘ Space`).
3. Type `legacyScreenSaver` into the search field at the top right.
4. Select each entry found, click the **✕** button in the toolbar and choose **Force Quit**. This is safe — macOS starts the process again when it's needed.
5. Open **System Settings → Screen Saver** again and select **MacDefrag**.

Alternatively, simply log out and back in, or restart the Mac.

### MacDefrag appears twice in the list

**What happens:** The list shows **MacDefrag** two times.

**Why:** One copy is installed for you only and another one for all users.

**What to do:** Delete one of them as described under [Uninstalling](#uninstalling) — usually the older one — then quit System Settings and open it again. Deleting the copy in `/Library/Screen Savers` asks for an administrator password.

### No sound

**What happens:** You don't hear the hard-disk sounds.

**What to do:**

- **Sound only plays in full screen.** The small preview in **System Settings → Screen Saver** is intentionally always silent, so it doesn't make noise while you're browsing the settings. To hear it, wait for the screen saver to start, or click **Options…** and then **Test Saver…** to start it in full screen right away.
- **Switch the sounds on.** Click **Options…**, tick **Play hard-disk sounds**, move the **Volume** slider up and click **OK**. Sounds are off by default.
- **Check the Mac's volume** and that the right output (speakers or headphones) is selected in the menu bar or under **System Settings → Sound**.
- If you just changed the setting and it still is silent, see [After an update the old version keeps running](#after-an-update-the-old-version-keeps-running) — the same steps make new settings take effect.

### Removing MacDefrag

See [Uninstalling](#uninstalling).

---

## Project Structure

```
MacDefrag/
├── README.md
├── LICENSE
├── CHANGELOG.md            # What changed in each version (Keep a Changelog)
├── MacDefrag_Preview.jpg   # Photo of the screen saver on a desk monitor
├── MacDefrag.xcodeproj
├── docs/
│   └── Recherche-DOS-Programme.md  # Research (German): classic DOS programs as ideas for new themes
├── scripts/
│   ├── bump-version.sh     # Set a new version: Xcode version, build number, changelog
│   ├── release-notes.sh    # Print the changelog entry of a version
│   ├── notarize.sh         # Build, sign, notarize and staple a release ZIP
│   ├── notarize.conf       # Apple ID and team ID for notarize.sh (no secrets)
│   ├── preview.sh          # Smoke test: Gatekeeper check + render every theme and the settings sheet to PNG
│   └── preview/            # Small host program used by preview.sh
└── MacDefrag/
    ├── MacDefragView.h     # ScreenSaverView subclass interface
    ├── MacDefragView.m     # All animation logic and drawing
    ├── MacDefrag.jpg       # Photo of the screen saver in action
    ├── thumbnail.png       # Picker thumbnail (90 × 58)
    └── thumbnail@2x.png    # Picker thumbnail, Retina (180 × 116)
```

---

## Technical Notes

- Runs at **30 fps** via `ScreenSaverView`'s `animateOneFrame`
- The fragmentation layout is regenerated on each `startAnimation` call using `arc4random` and sine waves — no two runs look identical
- Bad clusters are scattered randomly at ~1.5% density
- The defrag algorithm is a simple left-to-right compaction: the write head advances to the first free slot, the read head finds the next movable block, and they are swapped over three sub-frames (read → write → commit)
- **Theming is fully decoupled from the simulation**: a single cluster model drives every theme, which only changes the chrome, palette, and (for MS-DOS) the rendering style. The DOS theme renders the grid as run-length-grouped attributed glyphs in a monospaced font; the GUI themes render colored squares inside theme-specific window chrome
- **Audio** is generated by an `AVAudioSourceNode` render callback: a low platter hum + faint whine, with short filtered-noise "tick" voices (read/write) and a descending "seek" chirp triggered whenever the head jumps more than a row. Voices are added from the animation thread under an `os_unfair_lock`; the engine is only started for the full-screen saver (never the preview) and only when sounds are enabled. During the boot screen the hum is muted; a soft square-wave beep ends it and the hum then ramps up like a drive spinning up
- The **boot screen** is an extra phase (`DefragPhaseBoot`) entered only from `startAnimation`, so later cycles start directly with the scan. It is laid out as an 80×25 text screen scaled to the display

---

## Ideas for new themes

[`docs/Recherche-DOS-Programme.md`](docs/Recherche-DOS-Programme.md) (German) collects classic DOS programs whose look would make a good screen saver — ScanDisk, MS-DOS Setup, PKZIP, Norton Commander and more. For each it notes the look, a screenshot source, whether it fits the existing cluster map or needs its own animation, and who owns the name today. Favourites: ScanDisk, MS-DOS 6.22 Setup and PKZIP.

---

## Publishing a release

Requires the “Developer ID Application” certificate of team `28AS78GU5K` in the login keychain and an app-specific password for the Apple ID in `scripts/notarize.conf`.

Versions have three parts, `MAJOR.MINOR.PATCH` (e.g. `0.6.0`, `0.6.1`); release tags are `v` plus the version (e.g. `v0.6.0`). Every version has an entry in [`CHANGELOG.md`](CHANGELOG.md), which follows [Keep a Changelog](https://keepachangelog.com/). The version is shown in the settings sheet and in the Finder’s *Get Info* window of `MacDefrag.saver`.

1. While working, note every user-visible change under `## [Unreleased]` in `CHANGELOG.md` (headings `### Added`, `### Changed`, `### Fixed`, `### Removed`).
2. Run `scripts/bump-version.sh <version>` — e.g. `scripts/bump-version.sh 0.6.0`, or `patch` / `minor` / `major` to count up from the current version. In one step it sets the version in the Xcode project (`MARKETING_VERSION`), raises the build number (`CURRENT_PROJECT_VERSION`) by one, and turns the Unreleased notes into `## [<version>] - <today>`. It refuses malformed or lower version numbers and an empty Unreleased section. Don’t change the version by hand in Xcode. Review with `git diff` and commit.
3. Run `scripts/notarize.sh`. It first checks that the project version has an entry in `CHANGELOG.md` and stops with a hint if not. Credentials come from the notarytool keychain profile named in `notarize.conf` (create it once with `xcrun notarytool store-credentials`), otherwise from the environment variable `NOTARY_PASSWORD` or the keychain item named in `notarize.conf` — the password is never stored in the repository.
   The script builds for Apple silicon and Intel, signs with hardened runtime, submits to Apple, staples the ticket, writes `build/release/MacDefrag.saver.zip` and finally prints the release notes for this version. `scripts/release-notes.sh [version]` prints them again at any time.
4. Run `scripts/preview.sh`. It unpacks the ZIP like a download, checks that Gatekeeper accepts it as notarized, loads the screen saver and writes a snapshot of every theme (preview and full screen, always showing the cluster map), of the boot screen (`boot-*.png`) and of the settings sheet to `build/preview/`. It also checks which themes get the boot screen and that it hands over to the scan only once; any `FAIL` line makes it exit with an error. Nothing is installed and no sound plays. Look at the images.
5. On GitHub create a release with the tag `v<version>` (e.g. `v0.5.0`), paste the release notes from step 3 and attach `build/release/MacDefrag.saver.zip` under exactly that name, so the download links in this README keep working (they always point to the latest release).

---

## License

MIT — see [LICENSE](LICENSE) for details.

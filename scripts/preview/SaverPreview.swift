// Loads a built MacDefrag.saver bundle the same way the screen saver host does,
// runs its animation for a while and writes PNG snapshots — one per theme, both
// for the small System-Settings preview and for a full-screen view.
//
// Usage: SaverPreview <path/to/MacDefrag.saver> <output-dir>
// Sound is never started: startAnimation is not called, frames are driven by
// calling animateOneFrame directly. Because of that the theme snapshots always
// show the cluster map; the boot screen gets its own snapshots (boot-*.png).

import AppKit
import ScreenSaver

let args = CommandLine.arguments
guard args.count == 3 else {
    FileHandle.standardError.write("usage: SaverPreview <saver bundle> <output dir>\n".data(using: .utf8)!)
    exit(2)
}
let bundlePath = args[1]
let outDir = URL(fileURLWithPath: args[2], isDirectory: true)
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

guard let bundle = Bundle(path: bundlePath), bundle.load(),
      let cls = bundle.principalClass as? ScreenSaverView.Type else {
    FileHandle.standardError.write("Could not load screen saver bundle at \(bundlePath)\n".data(using: .utf8)!)
    exit(1)
}
print("Loaded \(bundle.bundleIdentifier ?? "?") \(bundle.infoDictionary?["CFBundleShortVersionString"] ?? "?") – class \(cls)")

_ = NSApplication.shared

let themes = ["dos", "win9x", "macos", "os2", "beos"]
let sizes: [(name: String, size: NSSize, preview: Bool, frames: Int)] = [
    ("preview", NSSize(width: 296, height: 184), true, 150),
    ("fullscreen", NSSize(width: 1440, height: 900), false, 150),
]

var failures = 0
for (themeIndex, theme) in themes.enumerated() {
    for s in sizes {
        guard let view = cls.init(frame: NSRect(origin: .zero, size: s.size), isPreview: s.preview) else {
            print("FAIL \(theme)/\(s.name): view could not be created"); failures += 1; continue
        }
        view.setValue(themeIndex, forKey: "themeSetting")
        view.perform(NSSelectorFromString("resolveTheme"))
        for _ in 0..<s.frames { view.animateOneFrame() }

        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            print("FAIL \(theme)/\(s.name): no bitmap"); failures += 1; continue
        }
        view.cacheDisplay(in: view.bounds, to: rep)
        let file = outDir.appendingPathComponent("\(theme)-\(s.name).png")
        try rep.representation(using: .png, properties: [:])!.write(to: file)
        print("ok   \(theme)/\(s.name) → \(file.lastPathComponent)")
    }
}

// Boot screen (V-1309). The theme snapshots above never call startAnimation,
// so they always show the map. Here the boot screen is started directly and
// checked: which themes/views get it, what it looks like, and that it hands
// over to the scan exactly once.
let phaseScan = 0, phaseBoot = 4
let bootThemes: Set<String> = ["dos", "win9x", "os2"]
func phase(_ v: ScreenSaverView) -> Int { (v.value(forKey: "phase") as? Int) ?? -1 }
func wantsBoot(_ v: ScreenSaverView) -> Bool { (v.value(forKey: "wantsBootScreen") as? Bool) ?? false }
func check(_ ok: Bool, _ what: String) {
    if ok { print("ok   \(what)") } else { print("FAIL \(what)"); failures += 1 }
}

for (themeIndex, theme) in themes.enumerated() {
    for s in sizes {
        guard let view = cls.init(frame: NSRect(origin: .zero, size: s.size), isPreview: s.preview) else { continue }
        view.setValue(themeIndex, forKey: "themeSetting")
        view.perform(NSSelectorFromString("resolveTheme"))
        view.setValue(true, forKey: "bootEnabled")
        let expected = !s.preview && bootThemes.contains(theme)
        check(wantsBoot(view) == expected, "boot \(theme)/\(s.name): boot screen \(expected ? "on" : "off")")
        view.setValue(false, forKey: "bootEnabled")
        check(!wantsBoot(view), "boot \(theme)/\(s.name): off when switched off in the options")
    }
}

for theme in themes where bootThemes.contains(theme) {
    let themeIndex = themes.firstIndex(of: theme)!
    guard let view = cls.init(frame: NSRect(x: 0, y: 0, width: 1440, height: 900), isPreview: false) else { continue }
    view.setValue(themeIndex, forKey: "themeSetting")
    view.perform(NSSelectorFromString("resolveTheme"))
    view.perform(NSSelectorFromString("beginBootScreen"))
    check(phase(view) == phaseBoot, "boot \(theme): starts with the boot screen")
    // Two snapshots: memory test counting, and everything detected.
    for (frames, label) in [(30, "memtest"), (90, "")] {
        while (view.value(forKey: "phaseFrames") as? Int ?? 0) < frames { view.animateOneFrame() }
        if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: rep)
            let name = label.isEmpty ? "boot-\(theme).png" : "boot-\(theme)-\(label).png"
            try rep.representation(using: .png, properties: [:])!.write(to: outDir.appendingPathComponent(name))
            print("ok   boot \(theme) → \(name)")
        }
    }
    var frames = 0
    while phase(view) == phaseBoot && frames < 300 { view.animateOneFrame(); frames += 1 }
    check(phase(view) == phaseScan, "boot \(theme): hands over to the scan after a few seconds")
    // Run a whole defrag cycle and into the next one: no second boot screen.
    var sawBootAgain = false, sawScanAgain = false, left = false
    for _ in 0..<20000 {
        view.animateOneFrame()
        let p = phase(view)
        if p == phaseBoot { sawBootAgain = true }
        if p != phaseScan { left = true } else if left { sawScanAgain = true; break }
    }
    check(sawScanAgain && !sawBootAgain, "boot \(theme): next cycle starts with the scan, no second boot screen")
}

// The options sheet must build as well.
if let v = cls.init(frame: NSRect(x: 0, y: 0, width: 296, height: 184), isPreview: true),
   v.hasConfigureSheet, let sheet = v.configureSheet, let content = sheet.contentView {
    // Snapshot the sheet too, so its layout (e.g. the version label) can be checked.
    // Render in light mode with the normal window background.
    let aqua = NSAppearance(named: .aqua)!
    sheet.appearance = aqua
    content.wantsLayer = true
    aqua.performAsCurrentDrawingAppearance {
        content.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    }
    if let rep = content.bitmapImageRepForCachingDisplay(in: content.bounds) {
        aqua.performAsCurrentDrawingAppearance {
            content.cacheDisplay(in: content.bounds, to: rep)
        }
        let file = outDir.appendingPathComponent("options-sheet.png")
        try rep.representation(using: .png, properties: [:])!.write(to: file)
    }
    print("ok   options sheet → options-sheet.png")
} else {
    print("FAIL options sheet"); failures += 1
}

exit(failures == 0 ? 0 : 1)

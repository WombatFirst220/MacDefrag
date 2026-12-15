// Loads a built MacDefrag.saver bundle the same way the screen saver host does,
// runs its animation for a while and writes PNG snapshots — one per theme, both
// for the small System-Settings preview and for full-screen views (16:10 and 16:9).
//
// Usage: SaverPreview <path/to/MacDefrag.saver> <output-dir>
// Sound is never started: startAnimation is not called, frames are driven by
// calling animateOneFrame directly.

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
    ("fullscreen", NSSize(width: 1440, height: 900), false, 150),   // 16:10 Mac display
    ("widescreen", NSSize(width: 1920, height: 1080), false, 150),  // 16:9 external display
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

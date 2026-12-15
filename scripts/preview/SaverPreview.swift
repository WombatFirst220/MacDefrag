// Loads a built MacDefrag.saver bundle the same way the screen saver host does,
// runs its animation for a while and writes PNG snapshots — one per theme, both
// for the small System-Settings preview and for a full-screen view — plus one of
// the BIOS boot screen for each PC look.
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
    ("fullscreen", NSSize(width: 1440, height: 900), false, 150),
]

var failures = 0
let bootPhase = 4   // DefragPhaseBoot
for (themeIndex, theme) in themes.enumerated() {
    for s in sizes {
        guard let view = cls.init(frame: NSRect(origin: .zero, size: s.size), isPreview: s.preview) else {
            print("FAIL \(theme)/\(s.name): view could not be created"); failures += 1; continue
        }
        view.setValue(themeIndex, forKey: "themeSetting")
        view.perform(NSSelectorFromString("resolveTheme"))
        for _ in 0..<s.frames { view.animateOneFrame() }
        if (view.value(forKey: "phase") as? Int) == bootPhase {
            print("FAIL \(theme)/\(s.name): shows the boot screen instead of the map"); failures += 1
        }

        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            print("FAIL \(theme)/\(s.name): no bitmap"); failures += 1; continue
        }
        view.cacheDisplay(in: view.bounds, to: rep)
        let file = outDir.appendingPathComponent("\(theme)-\(s.name).png")
        try rep.representation(using: .png, properties: [:])!.write(to: file)
        print("ok   \(theme)/\(s.name) → \(file.lastPathComponent)")
    }
}

// BIOS boot screen: the hosts show it from startAnimation, which this tool never
// calls — so the snapshots above always show the cluster map. Start it by hand
// for the three PC looks, snapshot it just after the beep, and check that it
// then hands over to the map on its own.
for (themeIndex, theme) in themes.enumerated() where ["dos", "win9x", "os2"].contains(theme) {
    guard let view = cls.init(frame: NSRect(x: 0, y: 0, width: 1440, height: 900), isPreview: false) else {
        print("FAIL boot-\(theme): view could not be created"); failures += 1; continue
    }
    view.setValue(themeIndex, forKey: "themeSetting")
    view.perform(NSSelectorFromString("resolveTheme"))
    view.perform(NSSelectorFromString("beginBootScreen"))
    for _ in 0..<150 { view.animateOneFrame() }
    if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
        view.cacheDisplay(in: view.bounds, to: rep)
        let file = outDir.appendingPathComponent("boot-\(theme).png")
        try rep.representation(using: .png, properties: [:])!.write(to: file)
        print("ok   boot-\(theme) → \(file.lastPathComponent)")
    } else {
        print("FAIL boot-\(theme): no bitmap"); failures += 1
    }
    for _ in 0..<60 { view.animateOneFrame() }
    if (view.value(forKey: "phase") as? Int) == bootPhase {
        print("FAIL boot-\(theme): still on the boot screen after 7 seconds"); failures += 1
    } else {
        print("ok   boot-\(theme) hands over to the cluster map")
    }
}

// When it is wanted: switched on, full screen, PC look only.
let bootCases: [(theme: Int, name: String, preview: Bool, enabled: Bool, expected: Bool)] = [
    (0, "dos", false, true, true), (1, "win9x", false, true, true), (3, "os2", false, true, true),
    (2, "macos", false, true, false), (4, "beos", false, true, false),
    (0, "dos/preview", true, true, false), (0, "dos/switched off", false, false, false),
]
for c in bootCases {
    let size = c.preview ? NSSize(width: 296, height: 184) : NSSize(width: 1440, height: 900)
    guard let view = cls.init(frame: NSRect(origin: .zero, size: size), isPreview: c.preview) else {
        print("FAIL boot screen for \(c.name): view could not be created"); failures += 1; continue
    }
    view.setValue(c.theme, forKey: "themeSetting")
    view.setValue(c.enabled, forKey: "bootEnabled")
    view.perform(NSSelectorFromString("resolveTheme"))
    let wants = (view.value(forKey: "wantsBootScreen") as? Bool) ?? false
    let label = "\(c.expected ? "boot screen" : "no boot screen") for \(c.name)"
    if wants == c.expected { print("ok   \(label)") } else { print("FAIL \(label)"); failures += 1 }
}

// The options sheet must build as well.
if let v = cls.init(frame: NSRect(x: 0, y: 0, width: 296, height: 184), isPreview: true),
   v.hasConfigureSheet, v.configureSheet != nil {
    print("ok   options sheet")
} else {
    print("FAIL options sheet"); failures += 1
}

exit(failures == 0 ? 0 : 1)

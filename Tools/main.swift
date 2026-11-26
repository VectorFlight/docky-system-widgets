// Loads .dockywidget bundles the way Docky does (principal class must conform
// to DockyWidgetPlugin), lets them sample for a few seconds, and renders each
// supported span to a PNG in light and dark appearance.
// With --store, renders one 512x512 dark preview per widget named <identifier>.png
// (the image size the Docky Widget Store recommends).
//
//   swiftc -swift-version 5 Shared/DockyWidgetPlugin.swift Tools/main.swift -o /tmp/dockybars-preview
//   /tmp/dockybars-preview [--store] <out-dir> build/*.dockywidget
import AppKit

var args = CommandLine.arguments
let storeMode = args.contains("--store")
args.removeAll { $0 == "--store" }
guard args.count >= 3 else { print("usage: preview [--store] <out-dir> <bundle>..."); exit(2) }
let outDir = URL(fileURLWithPath: args[1])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
_ = NSApplication.shared

let tile: CGFloat = storeMode ? 512 : 64
let corner = tile * 14 / 64
var views: [(String, NSView, NSAppearance.Name)] = []
var windows: [NSWindow] = []

for path in args[2...] {
    guard let bundle = Bundle(path: path), bundle.load() else { print("✗ load failed: \(path)"); exit(1) }
    guard let cls = bundle.principalClass else { print("✗ no principal class: \(path)"); exit(1) }
    guard let proto = NSProtocolFromString("DockyWidgetPlugin"), class_conformsToProtocol(cls, proto),
          let pluginType = cls as? DockyWidgetPlugin.Type else {
        print("✗ does not conform to DockyWidgetPlugin: \(path)"); exit(1)
    }
    let plugin = pluginType.init()
    print("✓ \(plugin.identifier)  \"\(plugin.displayName)\"  symbol=\(plugin.systemImageName)  spans=\(plugin.supportedSpanValues)  v\(plugin.version ?? "?")")

    for span in storeMode ? [1] : plugin.supportedSpanValues.map(\.intValue) {
        for appearance in storeMode ? [NSAppearance.Name.darkAqua] : [.aqua, .darkAqua] {
            let v = plugin.makeView(cornerRadius: corner, renderedSpanValue: span, isWithinStack: false,
                                    isExpanded: false, isExpandedPreviewOpen: false)
            let width = tile * CGFloat(span) + 8 * CGFloat(span - 1)
            let host = NSView(frame: NSRect(x: 0, y: 0, width: width, height: tile))
            host.wantsLayer = true
            host.layer?.cornerRadius = corner
            host.layer?.backgroundColor = (appearance == .darkAqua
                ? NSColor(white: 0.18, alpha: 1) : NSColor(white: 0.93, alpha: 1)).cgColor
            v.frame = host.bounds
            host.addSubview(v)
            let w = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.appearance = NSAppearance(named: appearance)
            w.contentView = host
            windows.append(w)
            views.append((storeMode ? plugin.identifier : "\(plugin.displayName.replacingOccurrences(of: " ", with: ""))-\(span)x-\(appearance == .darkAqua ? "dark" : "light")", host, appearance))
        }
    }
}

// Let the timers fire a few times. Burn some CPU so the CPU bar has something to show.
let burn = DispatchQueue.global()
var stop = false
for _ in 0..<4 { burn.async { var x = 0.0; while !stop { x += sin(x) } } }
RunLoop.main.run(until: Date().addingTimeInterval(4.5))
stop = true

for (name, host, appearance) in views {
    NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {
        host.subviews.first?.needsDisplay = true
        // Store previews: exactly tile x tile pixels, regardless of the display's scale.
        let rep = storeMode
            ? NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(tile), pixelsHigh: Int(tile),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            : host.bitmapImageRepForCachingDisplay(in: host.bounds)!
        rep.size = host.bounds.size
        host.cacheDisplay(in: host.bounds, to: rep)
        let url = outDir.appendingPathComponent("\(name).png")
        try! rep.representation(using: .png, properties: [:])!.write(to: url)
    }
    print("  tooltip[\(name)]: \(host.subviews.first?.toolTip ?? "nil")")
}

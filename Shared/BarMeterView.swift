import AppKit

struct MeterReading {
    /// 0...1
    var fraction: Double
    /// Short value shown in the wide layout, e.g. "37%".
    var valueText: String
    /// Full description used as the tooltip.
    var detail: String
}

protocol MeterSource: AnyObject {
    /// nil = no new data this time; keep showing the last reading.
    func sample() -> MeterReading?
}

/// A single bar meter identified by an SF Symbol.
/// One tile: large icon on the left, vertical bar on the right.
/// Wider:    large icon on the left, value above a horizontal bar on the right.
final class BarMeterView: NSView {
    private let symbolName: String
    private let name: String
    private let source: MeterSource
    private let interval: TimeInterval
    private let cornerRadius: CGFloat
    private let onClick: () -> Void

    private var reading = MeterReading(fraction: 0, valueText: "–", detail: "")
    private var timer: Timer?

    /// - Parameters:
    ///   - symbolName: SF Symbol drawn as the widget's icon.
    ///   - name: Spoken by VoiceOver in place of a visible label.
    ///   - onClick: Runs on a click or a VoiceOver press.
    init(symbolName: String, name: String, source: MeterSource, interval: TimeInterval, cornerRadius: CGFloat,
         onClick: @escaping () -> Void) {
        self.symbolName = symbolName
        self.name = name
        self.source = source
        self.interval = interval
        self.cornerRadius = cornerRadius
        self.onClick = onClick
        super.init(frame: NSRect(x: 0, y: 0, width: 64, height: 64))
        wantsLayer = true
        setAccessibilityElement(true)
        setAccessibilityRole(.levelIndicator)
        setAccessibilityLabel(name)
        apply(source.sample() ?? reading)   // primes deltas (CPU) and gives an initial value
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    deinit { timer?.invalidate() }

    // Only sample while on screen.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate()
        timer = nil
        guard window != nil else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.tick() }
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.tick() }
        t.tolerance = interval * 0.1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    // MARK: Click

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // Overridden so the press is not passed up; the action runs on mouseUp.
    override func mouseDown(with event: NSEvent) {}

    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onClick() }
    }

    override func accessibilityPerformPress() -> Bool {
        onClick()
        return true
    }

    private func tick() {
        guard let next = source.sample() else { return }
        let changed = abs(next.fraction - reading.fraction) >= 0.004 || next.valueText != reading.valueText
        apply(next)
        if changed { needsDisplay = true }
    }

    private func apply(_ r: MeterReading) {
        reading = r
        toolTip = r.detail
        setAccessibilityValue(r.valueText)
    }

    // MARK: Drawing

    private var isWide: Bool { bounds.width > bounds.height * 1.4 }

    override func draw(_ dirtyRect: NSRect) {
        if isWide { drawWide() } else { drawSquare() }
    }

    /// Icon over the empty part of the track. Resolved at draw time so it
    /// follows light/dark appearance (a cached copy keeps the first appearance).
    private var iconOnTrack: NSColor {
        effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.85) : NSColor(white: 0, alpha: 0.75)
    }
    /// Icon where the colored fill covers it: dark ink reads on green, amber and red alike.
    private let iconOnFill = NSColor(white: 0, alpha: 0.80)

    /// One tile: a tall, wide bar that fills from the bottom, icon centered inside.
    private func drawSquare() {
        let b = bounds
        let track = NSRect(x: b.width * 0.18, y: b.height * 0.10,
                           width: b.width * 0.64, height: b.height * 0.80)

        // Same height for every icon; wide symbols (the RAM stick) may use
        // more of the bar's width instead of being shrunk to fit a square.
        let iconH = track.width * 0.68
        let iconW = min(iconH * symbolAspect, track.width * 0.86)
        let icon = NSRect(x: track.midX - iconW / 2, y: track.midY - iconH / 2, width: iconW, height: iconH)

        drawBar(in: track, vertical: true) { ink in
            self.drawSymbol(in: icon, color: ink)
        }
    }

    /// Two tiles: a full-width bar that fills from the left, icon at the
    /// start and the percentage at the end, both inside the bar.
    private func drawWide() {
        let b = bounds
        let pad = max(b.height * 0.12, cornerRadius * 0.35)
        let track = b.insetBy(dx: pad, dy: pad)

        let inset = track.height * 0.20
        let iconH = track.height * 0.60
        let icon = NSRect(x: track.minX + inset, y: track.midY - iconH / 2,
                          width: iconH * min(symbolAspect, 1.4), height: iconH)
        let text = NSRect(x: icon.maxX, y: track.minY, width: track.maxX - inset - icon.maxX, height: track.height)
        let font = NSFont.monospacedDigitSystemFont(ofSize: track.height * 0.40, weight: .bold)

        drawBar(in: track, vertical: false) { ink in
            self.drawSymbol(in: icon, color: ink)
            self.drawText(self.reading.valueText, font: font, color: ink, in: text, align: .right)
        }
    }

    /// Width ÷ height of the SF Symbol.
    private lazy var symbolAspect: CGFloat = {
        guard let s = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?.size,
              s.height > 0 else { return 1 }
        return s.width / s.height
    }()

    private func drawSymbol(in box: NSRect, color: NSColor) {
        let config = NSImage.SymbolConfiguration(pointSize: box.height, weight: .semibold)
            .applying(.init(paletteColors: [color]))
        guard let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
                .withSymbolConfiguration(config) else { return }

        // Fit inside the box, keeping the symbol's own aspect ratio.
        let size = image.size
        let scale = min(box.width / size.width, box.height / size.height)
        let w = size.width * scale, h = size.height * scale
        image.draw(in: NSRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h))
    }

    /// Draws the track and fill, then calls `content` twice with a different
    /// ink each time: once clipped to the empty part of the track and once
    /// clipped to the filled part. Anything the fill covers switches to the
    /// dark ink at the fill's edge, so it stays readable at every level.
    private func drawBar(in track: NSRect, vertical: Bool, content: (NSColor) -> Void) {
        let radius = min(track.width, track.height) * 0.30
        let trackPath = NSBezierPath(roundedRect: track, xRadius: radius, yRadius: radius)
        NSColor.labelColor.withAlphaComponent(0.14).setFill()
        trackPath.fill()

        let f = CGFloat(min(1, max(0, reading.fraction)))
        var filled = track, empty = track
        if vertical {
            filled.size.height *= f
            empty.origin.y = filled.maxY
            empty.size.height = track.maxY - filled.maxY
        } else {
            filled.size.width *= f
            empty.origin.x = filled.maxX
            empty.size.width = track.maxX - filled.maxX
        }

        // Empty part: icon in the normal label color.
        NSGraphicsContext.saveGraphicsState()
        trackPath.addClip()
        NSBezierPath(rect: empty).addClip()
        content(iconOnTrack)
        NSGraphicsContext.restoreGraphicsState()

        guard f > 0 else { return }

        // Filled part: flat-edged fill, then the icon in dark ink on top.
        NSGraphicsContext.saveGraphicsState()
        trackPath.addClip()
        NSBezierPath(rect: filled).addClip()
        Self.color(for: reading.fraction).setFill()
        filled.fill()
        content(iconOnFill)
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Green at 0%, through amber, to red at 100%.
    private static func color(for fraction: Double) -> NSColor {
        let f = min(1, max(0, fraction))
        return NSColor(calibratedHue: 0.33 * (1 - f), saturation: 0.75, brightness: 0.88, alpha: 1)
    }

    private func drawText(_ s: String, font: NSFont, color: NSColor, in rect: NSRect, align: NSTextAlignment) {
        let para = NSMutableParagraphStyle()
        para.alignment = align
        para.lineBreakMode = .byClipping
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: para]
        let size = (s as NSString).size(withAttributes: attrs)
        let r = NSRect(x: rect.minX, y: rect.midY - size.height / 2, width: rect.width, height: size.height)
        (s as NSString).draw(in: r, withAttributes: attrs)
    }
}

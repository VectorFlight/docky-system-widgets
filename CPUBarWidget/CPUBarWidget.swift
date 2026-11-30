import AppKit
import Darwin

/// Overall CPU load (all cores combined), from host_statistics tick deltas.
final class CPULoadSource: MeterSource {
    private let host = mach_host_self()
    private var previous: [UInt32]?
    private var previousTime: TimeInterval = 0

    /// Returns nil when called too soon after the last sample (e.g. two timer
    /// fires coalesced under load): too few ticks have accrued to measure, so the
    /// view keeps its current value instead of flashing 0%.
    func sample() -> MeterReading? {
        let time = ProcessInfo.processInfo.systemUptime
        if previous != nil, time - previousTime < 0.25 { return nil }

        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard kr == KERN_SUCCESS else {
            return MeterReading(fraction: 0, valueText: "–", detail: "CPU: unavailable")
        }

        // cpu_ticks order: USER, SYSTEM, IDLE, NICE
        let t = info.cpu_ticks
        let now = [t.0, t.1, t.2, t.3]
        defer { previous = now; previousTime = time }
        guard let prev = previous else {
            return MeterReading(fraction: 0, valueText: "–", detail: "CPU: measuring…")
        }

        let d = zip(now, prev).map { Double($0 &- $1) }   // &- handles counter wrap
        let total = d.reduce(0, +)
        guard total > 0 else { return nil }
        let load = (total - d[2]) / total
        let user = (d[0] + d[3]) / total, system = d[1] / total
        let pct = Int((load * 100).rounded())
        return MeterReading(
            fraction: load,
            valueText: "\(pct)%",
            detail: "CPU: \(pct)% load (user \(Int((user * 100).rounded()))%, system \(Int((system * 100).rounded()))%)")
    }
}

@objc(VFCPUBarWidget)
public final class CPUBarWidget: NSObject, DockyWidgetPlugin {
    public override init() { super.init() }

    public var identifier: String { "io.github.vectorflight.CPUBar" }
    public var displayName: String { "CPU Bar" }
    public var systemImageName: String { "cpu" }
    public var author: String { "VectorFlight" }
    public var version: String { "1.1.0" }

    public var defaultSpanValue: Int { 1 }
    public var supportedSpanValues: [NSNumber] { [1, 2] }
    public var expansionWidthTiles: Int { 1 }
    public var expansionHeightTiles: Int { 1 }
    public var isExpandable: Bool { false }
    public var includesInPalette: Bool { true }
    public var includesInSmartStack: Bool { true }

    public func makeView(cornerRadius: Double, renderedSpanValue: Int, isWithinStack: Bool,
                         isExpanded: Bool, isExpandedPreviewOpen: Bool) -> NSView {
        BarMeterView(symbolName: "cpu", name: "CPU", source: CPULoadSource(), interval: 1.0, cornerRadius: cornerRadius,
                     onClick: { ActivityMonitor.open(tab: .cpu) })
    }
}

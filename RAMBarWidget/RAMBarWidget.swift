import AppKit
import Darwin

/// Memory used, computed the way Activity Monitor's "Memory Used" is:
/// app memory (internal − purgeable) + wired + compressed. File cache is not counted.
final class MemoryUsageSource: MeterSource {
    private let host = mach_host_self()
    private let total = ProcessInfo.processInfo.physicalMemory
    private let pageSize: UInt64 = {
        var size: vm_size_t = 0
        host_page_size(mach_host_self(), &size)
        return UInt64(size)
    }()

    func sample() -> MeterReading? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard kr == KERN_SUCCESS, total > 0 else {
            return MeterReading(fraction: 0, valueText: "–", detail: "RAM: unavailable")
        }

        let anonymous = UInt64(stats.internal_page_count)
        let purgeable = UInt64(stats.purgeable_count)
        let appPages = anonymous > purgeable ? anonymous - purgeable : 0
        let usedPages = appPages + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)
        let used = min(usedPages * pageSize, total)

        let fraction = Double(used) / Double(total)
        let pct = Int((fraction * 100).rounded())
        return MeterReading(
            fraction: fraction,
            valueText: "\(pct)%",
            detail: "RAM: \(Self.gb(used)) of \(Self.gb(total)) used (\(pct)%)")
    }

    private static func gb(_ bytes: UInt64) -> String {
        String(format: "%.1f GB", Double(bytes) / 1_073_741_824)
    }
}

@objc(VFRAMBarWidget)
public final class RAMBarWidget: NSObject, DockyWidgetPlugin {
    public override init() { super.init() }

    public var identifier: String { "io.github.vectorflight.RAMBar" }
    public var displayName: String { "RAM Bar" }
    public var systemImageName: String { "memorychip" }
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
        BarMeterView(symbolName: "memorychip", name: "RAM", source: MemoryUsageSource(), interval: 2.0, cornerRadius: cornerRadius,
                     onClick: { ActivityMonitor.open(tab: .memory) })
    }
}

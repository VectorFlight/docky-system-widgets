import AppKit

/// Mirror of the protocol Docky 0.9.7 looks up by name when it loads a
/// `.dockywidget` bundle. Selectors and types match the app's ObjC metadata,
/// so the bundle's principal class is accepted as conforming.
@objc(DockyWidgetPlugin)
public protocol DockyWidgetPlugin {
    init()

    var identifier: String { get }
    var displayName: String { get }
    /// SF Symbol shown in Docky's widget palette.
    var systemImageName: String { get }

    /// Tile span (1 = one tile wide). Docky offers spans 1 through 3.
    var defaultSpanValue: Int { get }
    var supportedSpanValues: [NSNumber] { get }

    var expansionWidthTiles: Int { get }
    var expansionHeightTiles: Int { get }
    var isExpandable: Bool { get }
    var includesInPalette: Bool { get }
    var includesInSmartStack: Bool { get }

    @objc optional var author: String { get }
    @objc optional var version: String { get }

    func makeView(cornerRadius: Double,
                  renderedSpanValue: Int,
                  isWithinStack: Bool,
                  isExpanded: Bool,
                  isExpandedPreviewOpen: Bool) -> NSView
}

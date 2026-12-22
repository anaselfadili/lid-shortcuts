import AppKit
import SwiftUI

/// The panel under the menu bar icon. macOS places a popover using its size at that moment,
/// so the real size has to be known before it opens or its top ends up off the screen.
final class PanelPopover {
    private let popover = NSPopover()
    private let host: NSHostingController<PanelView>
    var isShown: Bool { popover.isShown }
    var view: NSView { host.view }

    init(_ controller: Controller) {
        host = NSHostingController(rootView: PanelView(c: controller))
        host.sizingOptions = .preferredContentSize       // follows the panel if its text gets longer while open
        popover.behavior = .transient
        popover.contentViewController = host
    }
    func show(under button: NSView) {
        popover.contentSize = host.view.fittingSize
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
    func close() { popover.performClose(nil) }
}

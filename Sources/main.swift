import AppKit
import Combine
import ServiceManagement
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let controller = Controller()
    private var item: NSStatusItem!
    private lazy var popover = PanelPopover(controller)
    private var window: NSWindow?
    private var watch: AnyCancellable?
    private var signalSource: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(togglePopover)
        watch = controller.$state.removeDuplicates().sink { [weak self] state in
            func symbol(_ name: String) -> NSImage? { NSImage(systemSymbolName: name, accessibilityDescription: "Lid Shortcuts") }
            // Older macOS versions may not have the crossed-out laptop.
            self?.item.button?.image = (state == .down ? symbol("laptopcomputer.slash") : nil) ?? symbol("laptopcomputer")
        }
        // Being killed politely (logout, kill) must also unmute the microphone.
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        signalSource = source
        controller.start()
        log.info("opens at login: \(SMAppService.mainApp.status == .enabled)")
        if !UserDefaults.standard.bool(forKey: "welcomed") {
            UserDefaults.standard.set(true, forKey: "welcomed")
            showWindow()
        }
    }

    func applicationWillTerminate(_ notification: Notification) { controller.stop() }

    /// Opening the app again shows its panel as a window, in case the menu bar icon is hidden by the notch.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return false
    }

    @objc private func togglePopover() {
        guard let button = item.button else { return }
        if popover.isShown { return popover.close() }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(under: button)
    }

    private func showWindow() {
        if window == nil {
            let panel = NSHostingController(rootView: PanelView(c: controller))
            let w = NSWindow(contentViewController: panel)
            w.title = "Lid Shortcuts"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.setContentSize(panel.view.fittingSize)
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

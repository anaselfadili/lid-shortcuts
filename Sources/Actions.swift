import AppKit
import os

let log = Logger(subsystem: "io.github.anaselfadili.lid-shortcuts", category: "app")

/// Pauses what is playing, and resumes it only if this pause is what stopped it.
final class MusicAction {
    private var before: Set<pid_t> = []
    private var stopped = false
    private var resumeUntil: Date?

    private func playing() -> Set<pid_t> {
        var pids = [pid_t](repeating: 0, count: 64)
        let n = playing_processes(&pids, Int32(pids.count))
        return Set(pids.prefix(Int(n)))
    }
    func pause() {
        resumeUntil = nil
        stopped = false
        before = playing()
        guard !before.isEmpty else { return }
        log.info("pausing playback")
        _ = media_pause()
    }
    func resume() { if !before.isEmpty { resumeUntil = Date().addingTimeInterval(5) } }
    func forget() { before = []; stopped = false; resumeUntil = nil }

    /// Players can take a few seconds to let go of the speakers, so this keeps looking.
    func tick() {
        guard !before.isEmpty else { return }
        if !stopped {
            let gone = before.subtracting(playing())
            stopped = gone.contains { kill($0, 0) == 0 }          // stopped playing but still open
        }
        guard let limit = resumeUntil else { return }
        if stopped { log.info("resuming playback"); _ = media_play(); forget() }
        else if Date() > limit { forget() }
    }
}

/// Mutes the microphone and remembers it on disk, so a crash can't leave it muted for good.
final class MicAction {
    private let defaults: UserDefaults
    private static let key = "mutedMicrophone"
    private(set) var failed = false
    init(_ defaults: UserDefaults) { self.defaults = defaults }

    func mute() {
        var uid = [CChar](repeating: 0, count: 256), volume: Float = -1
        let result = mic_mute(&uid, 256, &volume)
        failed = result == MIC_FAILED
        guard result == MIC_MUTED else { return }                 // already muted: not ours to undo
        defaults.set(["uid": String(cString: uid), "volume": volume], forKey: Self.key)
        log.info("microphone muted")
    }
    func restore() {
        guard let saved = defaults.dictionary(forKey: Self.key), let uid = saved["uid"] as? String else { return }
        let ok = mic_restore(uid, (saved["volume"] as? NSNumber)?.floatValue ?? -1)
        defaults.removeObject(forKey: Self.key)
        log.info("microphone restored: \(ok)")
    }
}

/// Black windows over every screen. Takes the keyboard too, so nothing is typed into the hidden apps.
final class CoverAction {
    private final class CoverPanel: NSPanel {
        var dismiss: () -> Void = {}
        override var canBecomeKey: Bool { true }
        override func mouseDown(with event: NSEvent) { dismiss() }
        override func keyDown(with event: NSEvent) { if event.keyCode == 53 { dismiss() } }
    }
    private var panels: [CoverPanel] = []
    var isShown: Bool { !panels.isEmpty }

    func show() {
        hide()
        for screen in NSScreen.screens {
            let p = CoverPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.level = .screenSaver
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            p.backgroundColor = .black
            p.hidesOnDeactivate = false
            p.isReleasedWhenClosed = false
            p.dismiss = { [weak self] in self?.hide() }
            let hint = NSTextField(labelWithString: "Raise the screen, click, or press Esc to show it again")
            hint.textColor = NSColor(white: 0.42, alpha: 1)
            hint.font = .systemFont(ofSize: 14)
            hint.sizeToFit()
            hint.setFrameOrigin(NSPoint(x: (screen.frame.width - hint.frame.width) / 2, y: 40))
            p.contentView?.addSubview(hint)
            p.setFrame(screen.frame, display: true)
            p.orderFrontRegardless()
            panels.append(p)
        }
        panels.first?.makeKey()
        log.info("screen covered")
    }
    func hide() {
        guard isShown else { return }
        panels.forEach { $0.close() }
        panels = []
        log.info("screen uncovered")
    }
}

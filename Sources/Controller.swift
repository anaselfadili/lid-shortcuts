import AppKit

/// Watches the lid and runs the chosen actions.
final class Controller: ObservableObject {
    @Published private(set) var angle: Int?
    @Published private(set) var state = LidLogic.State.waiting
    @Published private(set) var micFailed = false
    private(set) var sensorSeen = false          // false for good on a Mac without a lid sensor
    @Published var trigger: Int { didSet { guard trigger != oldValue else { return }; defaults.set(trigger, forKey: "trigger"); logic.setTrigger(trigger); state = logic.state } }
    @Published var pausesMusic: Bool { didSet { defaults.set(pausesMusic, forKey: "pausesMusic") } }
    @Published var mutesMic: Bool { didSet { defaults.set(mutesMic, forKey: "mutesMic") } }
    @Published var coversScreen: Bool { didSet { defaults.set(coversScreen, forKey: "coversScreen") } }

    let music = MusicAction(), cover = CoverAction()
    let mic: MicAction
    private let defaults: UserDefaults
    private let readAngle: () -> Int
    private var logic: LidLogic
    private var timer: Timer?
    private var failures = 0

    init(defaults: UserDefaults = .standard, readAngle: @escaping () -> Int = { Int(lid_angle()) }) {
        defaults.register(defaults: ["trigger": 75, "pausesMusic": true, "mutesMic": true, "coversScreen": true])
        self.defaults = defaults
        self.readAngle = readAngle
        let t = min(max(defaults.integer(forKey: "trigger"), 40), 100)
        trigger = t
        logic = LidLogic(trigger: t)
        pausesMusic = defaults.bool(forKey: "pausesMusic")
        mutesMic = defaults.bool(forKey: "mutesMic")
        coversScreen = defaults.bool(forKey: "coversScreen")
        mic = MicAction(defaults)
    }

    func start() {
        mic.restore()                            // left muted by a crash
        tick()
        log.info("started, lid at \(self.angle ?? -1) degrees")
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
        t.tolerance = 0.02
        RunLoop.main.add(t, forMode: .common)    // keeps working while a menu or slider is held
        timer = t
    }

    func stop() {
        timer?.invalidate()
        undo(resumeMusic: false)
    }

    private func tick() {
        music.tick()
        let reading = readAngle()
        guard reading >= 0 else {
            failures += 1
            if failures == 20 {                  // two seconds without the sensor: never leave things hidden or muted
                angle = nil
                undo(resumeMusic: false)
                logic = LidLogic(trigger: trigger)
                state = logic.state
            }
            return
        }
        failures = 0
        sensorSeen = true
        if angle != reading { angle = reading }
        let event = logic.update(reading)
        if state != logic.state { state = logic.state }
        switch event {
        case .lowered:
            log.info("tilted down at \(reading) degrees")
            if coversScreen { cover.show() }
            if mutesMic { mic.mute(); micFailed = mic.failed }
            if pausesMusic { music.pause() }
        case .raised:
            log.info("raised at \(reading) degrees")
            undo(resumeMusic: true)
        case .shut:
            // With another display the Mac stays awake when shut, so put everything back for it.
            log.info("shut")
            undo(resumeMusic: NSScreen.screens.contains { !$0.isBuiltIn })
        case nil: break
        }
    }

    private func undo(resumeMusic: Bool) {
        cover.hide()
        mic.restore()
        if resumeMusic { music.resume() } else { music.forget() }
    }
}

extension NSScreen {
    var isBuiltIn: Bool {
        guard let id = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { return false }
        return CGDisplayIsBuiltin(id) != 0
    }
}

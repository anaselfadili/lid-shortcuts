/// Turns lid angles into "tilted down" and "raised" events. No hardware here, so it can be tested.
struct LidLogic {
    enum State { case waiting, up, down }
    enum Event { case lowered, raised, shut }

    static let shutAngle = 15                    // below this the laptop is closed, not tilted
    static let margin = 4                        // stops flickering around the trigger angle

    private(set) var state = State.waiting       // must see the lid open once before it can fire
    private(set) var trigger: Int
    private var lowReadings = 0

    init(trigger: Int) { self.trigger = trigger }

    var armAngle: Int { trigger + Self.margin }

    mutating func setTrigger(_ value: Int) {
        trigger = value
        if state == .up { state = .waiting }     // dragging the slider past the current angle must not fire
        lowReadings = 0
    }

    mutating func update(_ angle: Int) -> Event? {
        if angle <= Self.shutAngle {
            defer { state = .waiting; lowReadings = 0 }
            return state == .down ? .shut : nil
        }
        switch state {
        case .waiting:
            if angle >= armAngle { state = .up }
        case .up:
            lowReadings = angle < trigger ? lowReadings + 1 : 0
            if lowReadings >= 2 { state = .down; lowReadings = 0; return .lowered }
        case .down:
            if angle >= armAngle { state = .up; return .raised }
        }
        return nil
    }
}

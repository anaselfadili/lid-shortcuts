import ServiceManagement
import SwiftUI

struct PanelView: View {
    @ObservedObject var c: Controller
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginProblem = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            LidDrawing(angle: c.angle, trigger: c.trigger, active: c.state == .down).frame(height: 132)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Tilt below")
                    Spacer()
                    Text("\(c.trigger)°").monospacedDigit().foregroundColor(.secondary)
                }
                Slider(value: Binding(get: { Double(c.trigger) }, set: { c.trigger = Int(($0 / 5).rounded()) * 5 }), in: 40...100)
                    .accessibilityLabel("Trigger angle")
            }
            Divider()
            VStack(alignment: .leading, spacing: 9) {
                row("Black out the screen", $c.coversScreen)
                row("Mute the microphone", $c.mutesMic)
                if c.micFailed { note("This microphone can’t be muted by apps.") }
                row("Pause music and video", $c.pausesMusic)
            }
            Divider()
            row("Open at login", Binding(get: { opensAtLogin }, set: setLogin))
            if loginProblem { note("Move the app to Applications, then try again.") }
            HStack {
                Spacer()
                Button("Quit Lid Shortcuts") { NSApp.terminate(nil) }
            }
        }
        .padding(18)
        .frame(width: 300)
    }

    private var title: String {
        guard c.angle != nil else { return c.sensorSeen ? "Can’t read the lid" : "No lid sensor found" }
        switch c.state {
        case .down: return "Tilted down"
        case .up: return "Ready"
        case .waiting: return "Open the lid a little more"
        }
    }
    private var detail: String {
        guard c.angle != nil else {
            return c.sensorSeen ? "This Mac’s lid sensor isn’t answering."
                                : "This Mac has no lid sensor the app can read, so tilting the screen won’t do anything."
        }
        switch c.state {
        case .down: return "Raise the screen past \(c.trigger + LidLogic.margin)° to undo."
        case .up: return "Tilt the screen below \(c.trigger)° to start."
        case .waiting: return "Open it past \(c.trigger + LidLogic.margin)°, or lower the trigger angle."
        }
    }
    private func row(_ label: String, _ on: Binding<Bool>) -> some View {
        HStack { Text(label); Spacer(); Toggle(label, isOn: on).labelsHidden().toggleStyle(.switch).controlSize(.small) }
    }
    private func note(_ text: String) -> some View {
        Text(text).font(.caption).foregroundColor(.secondary)
    }
    private func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginProblem = false
        } catch { loginProblem = on }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}

/// The laptop from the side: the live lid, and the range that triggers the actions.
/// Made of plain shapes, not a Canvas: Canvas needs Metal, which crashes on Macs without a full graphics driver (virtual machines).
struct LidDrawing: View {
    let angle: Int?
    let trigger: Int
    let active: Bool

    var body: some View {
        GeometryReader { area in
            let size = area.size
            let hinge = CGPoint(x: size.width * 0.60, y: size.height - 14), length = min(size.height - 26, size.width * 0.5)
            let point = { (degrees: Int) -> CGPoint in
                let a = Double(degrees) * .pi / 180
                return CGPoint(x: hinge.x - length * cos(a), y: hinge.y - length * sin(a))
            }
            ZStack {
                Path { p in
                    p.move(to: hinge)
                    for d in stride(from: LidLogic.shutAngle, through: trigger, by: 1) { p.addLine(to: point(d)) }
                    p.closeSubpath()
                }
                .fill(Color.accentColor.opacity(active ? 0.32 : 0.16))
                line(hinge, point(trigger)).stroke(Color.accentColor, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                line(hinge, point(0)).stroke(Color.primary, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                if let angle {
                    line(hinge, point(angle)).stroke(active ? Color.accentColor : .primary, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    Text("\(angle)°").font(.system(size: 22, weight: .semibold)).monospacedDigit()
                        .padding(.trailing, 4).padding(.bottom, size.height - hinge.y + 6)
                        .frame(width: size.width, height: size.height, alignment: .bottomTrailing)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(angle.map { "Lid at \($0) degrees, trigger at \(trigger) degrees" } ?? "Lid angle unknown")
    }

    private func line(_ from: CGPoint, _ to: CGPoint) -> Path { Path { $0.move(to: from); $0.addLine(to: to) } }
}

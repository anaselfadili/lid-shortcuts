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
struct LidDrawing: View {
    let angle: Int?
    let trigger: Int
    let active: Bool

    var body: some View {
        Canvas { g, size in
            let hinge = CGPoint(x: size.width * 0.60, y: size.height - 14), length = min(size.height - 26, size.width * 0.5)
            func point(_ degrees: Int, _ r: CGFloat) -> CGPoint {
                let a = Double(degrees) * .pi / 180
                return CGPoint(x: hinge.x - r * cos(a), y: hinge.y - r * sin(a))
            }
            var zone = Path()
            zone.move(to: hinge)
            for d in stride(from: LidLogic.shutAngle, through: trigger, by: 1) { zone.addLine(to: point(d, length)) }
            zone.closeSubpath()
            g.fill(zone, with: .color(.accentColor.opacity(active ? 0.32 : 0.16)))
            var edge = Path()
            edge.move(to: hinge); edge.addLine(to: point(trigger, length))
            g.stroke(edge, with: .color(.accentColor), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))

            var base = Path()
            base.move(to: hinge); base.addLine(to: CGPoint(x: hinge.x - length, y: hinge.y))
            g.stroke(base, with: .color(.primary), style: StrokeStyle(lineWidth: 7, lineCap: .round))
            guard let angle else { return }
            var lid = Path()
            lid.move(to: hinge); lid.addLine(to: point(angle, length))
            g.stroke(lid, with: .color(active ? .accentColor : .primary), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            g.draw(Text("\(angle)°").font(.system(size: 22, weight: .semibold)).monospacedDigit(),
                   at: CGPoint(x: size.width - 4, y: hinge.y - 6), anchor: .bottomTrailing)
        }
        .accessibilityElement()
        .accessibilityLabel(angle.map { "Lid at \($0) degrees, trigger at \(trigger) degrees" } ?? "Lid angle unknown")
    }
}

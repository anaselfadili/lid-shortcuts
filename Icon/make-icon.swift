// Draws the icon's artwork: a laptop from the side, its lid tilting down. macOS adds the tile from icon.json.
// Only needed after changing the drawing: swift Icon/make-icon.swift Icon/AppIcon.icon/Assets/artwork.png
import AppKit
import SwiftUI

struct IconView: View {
    var body: some View {
        Canvas { g, _ in
            let hinge = CGPoint(x: 700, y: 724), length = 480.0
            func point(_ degrees: Double, _ r: Double) -> CGPoint {
                CGPoint(x: hinge.x - r * cos(degrees * .pi / 180), y: hinge.y - r * sin(degrees * .pi / 180))
            }
            func line(_ to: CGPoint, _ width: Double, _ color: Color) {
                var p = Path(); p.move(to: hinge); p.addLine(to: to)
                g.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            line(point(100, length), 58, .white.opacity(0.30))
            var arc = Path()
            arc.addArc(center: hinge, radius: 372, startAngle: .degrees(180 + 91), endAngle: .degrees(180 + 61), clockwise: true)
            g.stroke(arc, with: .color(Color(red: 1, green: 0.80, blue: 0.30)), style: StrokeStyle(lineWidth: 40, lineCap: .round))
            line(point(46, length), 58, .white)
            line(CGPoint(x: hinge.x - length, y: hinge.y), 78, .white)
        }
        .frame(width: 1024, height: 1024)
    }
}

MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: IconView())
    renderer.scale = 1
    guard let image = renderer.cgImage else { fatalError("could not draw the icon") }
    try! NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}

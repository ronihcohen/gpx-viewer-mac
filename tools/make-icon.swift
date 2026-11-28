// Draws the app icon and writes GPXViewer/Resources/AppIcon.icns.
// Usage: tools/make-icon.sh
import AppKit

let size = 1024.0
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"

let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext

// macOS icon grid: 824pt rounded square centred in 1024.
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

// Drop shadow under the tile.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
ctx.addPath(tilePath)
ctx.setFillColor(NSColor.black.cgColor)
ctx.fillPath()
ctx.restoreGState()

// Background gradient.
ctx.saveGState()
ctx.addPath(tilePath)
ctx.clip()
let colors = [NSColor(srgbRed: 0.10, green: 0.55, blue: 0.47, alpha: 1).cgColor,
              NSColor(srgbRed: 0.05, green: 0.30, blue: 0.38, alpha: 1).cgColor] as CFArray
let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 200, y: 924), end: CGPoint(x: 824, y: 100), options: [])

// Topographic contour lines around a hill.
let hill = CGPoint(x: 600, y: 610)
ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.13).cgColor)
ctx.setLineWidth(9)
for ring in 1...9 {
    let base = Double(ring) * 62
    let path = CGMutablePath()
    for step in 0...180 {
        let a = Double(step) / 180 * 2 * .pi
        let r = base * (1 + 0.13 * sin(3 * a + Double(ring) * 0.4) + 0.07 * cos(5 * a))
        let p = CGPoint(x: hill.x + r * cos(a) * 1.15, y: hill.y + r * sin(a))
        step == 0 ? path.move(to: p) : path.addLine(to: p)
    }
    path.closeSubpath()
    ctx.addPath(path)
    ctx.strokePath()
}

// The track.
let track = CGMutablePath()
track.move(to: CGPoint(x: 250, y: 260))
track.addCurve(to: CGPoint(x: 470, y: 470), control1: CGPoint(x: 420, y: 250), control2: CGPoint(x: 300, y: 440))
track.addCurve(to: CGPoint(x: 560, y: 700), control1: CGPoint(x: 640, y: 500), control2: CGPoint(x: 420, y: 660))
track.addCurve(to: CGPoint(x: 740, y: 690), control1: CGPoint(x: 650, y: 690), control2: CGPoint(x: 690, y: 590))

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 14, color: NSColor.black.withAlphaComponent(0.35).cgColor)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.addPath(track)
ctx.setStrokeColor(NSColor.white.cgColor)
ctx.setLineWidth(46)
ctx.strokePath()
ctx.restoreGState()

ctx.addPath(track)
ctx.setLineCap(.round)
ctx.setStrokeColor(NSColor(srgbRed: 1.0, green: 0.62, blue: 0.12, alpha: 1).cgColor)
ctx.setLineWidth(24)
ctx.strokePath()

// Start dot.
func dot(_ c: CGPoint, _ r: Double, _ color: NSColor) {
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillEllipse(in: CGRect(x: c.x - r - 10, y: c.y - r - 10, width: 2 * (r + 10), height: 2 * (r + 10)))
    ctx.setFillColor(color.cgColor)
    ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
}
dot(CGPoint(x: 250, y: 260), 34, NSColor(srgbRed: 0.20, green: 0.78, blue: 0.35, alpha: 1))

// Finish pin.
let tip = CGPoint(x: 740, y: 690)
let pin = CGMutablePath()
let head = CGPoint(x: tip.x, y: tip.y + 105)
pin.move(to: tip)
pin.addCurve(to: CGPoint(x: head.x - 62, y: head.y), control1: CGPoint(x: tip.x - 20, y: tip.y + 40), control2: CGPoint(x: head.x - 62, y: head.y - 40))
pin.addArc(center: head, radius: 62, startAngle: .pi, endAngle: 0, clockwise: true)
pin.addCurve(to: tip, control1: CGPoint(x: head.x + 62, y: head.y - 40), control2: CGPoint(x: tip.x + 20, y: tip.y + 40))
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 12, color: NSColor.black.withAlphaComponent(0.35).cgColor)
ctx.addPath(pin)
ctx.setFillColor(NSColor(srgbRed: 0.93, green: 0.22, blue: 0.20, alpha: 1).cgColor)
ctx.fillPath()
ctx.restoreGState()
ctx.setFillColor(NSColor.white.cgColor)
ctx.fillEllipse(in: CGRect(x: head.x - 25, y: head.y - 25, width: 50, height: 50))

ctx.restoreGState()
image.unlockFocus()

let rep = NSBitmapImageRep(cgImage: image.cgImage(forProposedRect: nil, context: nil, hints: nil)!)
rep.size = NSSize(width: size, height: size)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")

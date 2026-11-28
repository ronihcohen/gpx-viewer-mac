// Draws the GPX document icon: a page with a folded corner, the app icon
// in the middle and a "GPX" label. Run by tools/make-icon.sh.
// Usage: make-doc-icon <app icon 1024 png> <out png>
import AppKit

let size = 1024.0
let appIcon = NSImage(contentsOfFile: CommandLine.arguments[1])!
let out = CommandLine.arguments[2]

let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext

// Page outline with a folded top-right corner.
let page = CGRect(x: 212, y: 92, width: 600, height: 840)
let fold = 170.0
let pagePath = CGMutablePath()
pagePath.move(to: CGPoint(x: page.minX + 24, y: page.minY))
pagePath.addLine(to: CGPoint(x: page.maxX - 24, y: page.minY))
pagePath.addQuadCurve(to: CGPoint(x: page.maxX, y: page.minY + 24), control: CGPoint(x: page.maxX, y: page.minY))
pagePath.addLine(to: CGPoint(x: page.maxX, y: page.maxY - fold))
pagePath.addLine(to: CGPoint(x: page.maxX - fold, y: page.maxY))
pagePath.addLine(to: CGPoint(x: page.minX + 24, y: page.maxY))
pagePath.addQuadCurve(to: CGPoint(x: page.minX, y: page.maxY - 24), control: CGPoint(x: page.minX, y: page.maxY))
pagePath.addLine(to: CGPoint(x: page.minX, y: page.minY + 24))
pagePath.addQuadCurve(to: CGPoint(x: page.minX + 24, y: page.minY), control: CGPoint(x: page.minX, y: page.minY))
pagePath.closeSubpath()

// Page fill with a soft shadow.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: NSColor.black.withAlphaComponent(0.3).cgColor)
ctx.addPath(pagePath)
ctx.setFillColor(NSColor.white.cgColor)
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(pagePath)
ctx.clip()
let pageGradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                              colors: [NSColor(white: 1, alpha: 1).cgColor, NSColor(white: 0.93, alpha: 1).cgColor] as CFArray,
                              locations: [0, 1])!
ctx.drawLinearGradient(pageGradient, start: CGPoint(x: 0, y: page.maxY), end: CGPoint(x: 0, y: page.minY), options: [])
ctx.restoreGState()

ctx.addPath(pagePath)
ctx.setStrokeColor(NSColor(white: 0.72, alpha: 1).cgColor)
ctx.setLineWidth(5)
ctx.strokePath()

// The folded corner.
let corner = CGMutablePath()
corner.move(to: CGPoint(x: page.maxX - fold, y: page.maxY))
corner.addLine(to: CGPoint(x: page.maxX - fold, y: page.maxY - fold + 18))
corner.addQuadCurve(to: CGPoint(x: page.maxX - fold + 18, y: page.maxY - fold), control: CGPoint(x: page.maxX - fold, y: page.maxY - fold))
corner.addLine(to: CGPoint(x: page.maxX, y: page.maxY - fold))
corner.closeSubpath()
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: -4, height: -4), blur: 10, color: NSColor.black.withAlphaComponent(0.18).cgColor)
ctx.addPath(corner)
ctx.setFillColor(NSColor(white: 0.86, alpha: 1).cgColor)
ctx.fillPath()
ctx.restoreGState()
ctx.addPath(corner)
ctx.setStrokeColor(NSColor(white: 0.72, alpha: 1).cgColor)
ctx.setLineWidth(5)
ctx.strokePath()

// App icon in the middle (the PNG has a 100/1024 margin around its tile).
let iconSide = 500.0
appIcon.draw(in: NSRect(x: page.midX - iconSide / 2, y: 330, width: iconSide, height: iconSide))

// "GPX" label.
let font = NSFont.systemFont(ofSize: 138, weight: .bold)
let rounded = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 138) } ?? font
let label = NSAttributedString(string: "GPX", attributes: [
    .font: rounded,
    .foregroundColor: NSColor(srgbRed: 0.07, green: 0.40, blue: 0.40, alpha: 1),
    .kern: 6,
])
let labelSize = label.size()
label.draw(at: NSPoint(x: page.midX - labelSize.width / 2, y: 150))

image.unlockFocus()

let rep = NSBitmapImageRep(cgImage: image.cgImage(forProposedRect: nil, context: nil, hints: nil)!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")

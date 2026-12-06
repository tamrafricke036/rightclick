// Draws the app icon and writes it as a 1024×1024 PNG.
// Usage: swift scripts/make-icon.swift <output.png>
//
// The picture: a blank page with a "+" on it, and a mouse pointer clicking its corner,
// on the blue rounded tile macOS icons use.
import Cocoa

let size: CGFloat = 1024
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                              samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                              bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
let ctx = NSGraphicsContext.current!.cgContext
let rgb = CGColorSpaceCreateDeviceRGB()

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func gradient(_ colors: [CGColor], _ stops: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: rgb, colors: colors as CFArray, locations: stops)!
}

/// A closed shape through `points` with every corner rounded by its radius.
func rounded(_ points: [(CGPoint, CGFloat)]) -> CGPath {
    let path = CGMutablePath()
    let last = points[points.count - 1].0, first = points[0].0
    path.move(to: CGPoint(x: (last.x + first.x) / 2, y: (last.y + first.y) / 2))
    for (index, (point, radius)) in points.enumerated() {
        path.addArc(tangent1End: point, tangent2End: points[(index + 1) % points.count].0, radius: radius)
    }
    path.closeSubpath()
    return path
}

func withShadow(_ blur: CGFloat, _ dy: CGFloat, _ alpha: CGFloat, _ draw: () -> Void) {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: dy), blur: blur, color: color(0x06204A, alpha))
    draw()
    ctx.restoreGState()
}

func fill(_ path: CGPath, with gradient: CGGradient, from start: CGPoint, to end: CGPoint) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.drawLinearGradient(gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()
}

// MARK: Tile

let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
let tile = CGPath(roundedRect: tileRect, cornerWidth: 186, cornerHeight: 186, transform: nil)
withShadow(28, -12, 0.35) {
    ctx.addPath(tile)
    ctx.setFillColor(color(0x1A56DB))
    ctx.fillPath()
}
fill(tile, with: gradient([color(0x6CC1FF), color(0x2F86F6), color(0x1B4FD8)], [0, 0.5, 1]),
     from: CGPoint(x: 300, y: 924), to: CGPoint(x: 720, y: 100))
// A soft light from the top left.
ctx.saveGState()
ctx.addPath(tile)
ctx.clip()
ctx.drawRadialGradient(gradient([color(0xFFFFFF, 0.30), color(0xFFFFFF, 0)], [0, 1]),
                       startCenter: CGPoint(x: 300, y: 900), startRadius: 0,
                       endCenter: CGPoint(x: 300, y: 900), endRadius: 620, options: [])
ctx.restoreGState()

// MARK: Page

let page = CGRect(x: 272, y: 262, width: 420, height: 540)
let fold: CGFloat = 132
let pagePath = rounded([
    (CGPoint(x: page.minX, y: page.minY), 44),
    (CGPoint(x: page.minX, y: page.maxY), 44),
    (CGPoint(x: page.maxX - fold, y: page.maxY), 18),
    (CGPoint(x: page.maxX, y: page.maxY - fold), 18),
    (CGPoint(x: page.maxX, y: page.minY), 44),
])
withShadow(44, -20, 0.38) {
    ctx.addPath(pagePath)
    ctx.setFillColor(color(0xFFFFFF))
    ctx.fillPath()
}
fill(pagePath, with: gradient([color(0xFFFFFF), color(0xE9F1FF)], [0, 1]),
     from: CGPoint(x: page.minX, y: page.maxY), to: CGPoint(x: page.maxX, y: page.minY))

// The folded corner.
let foldPath = rounded([
    (CGPoint(x: page.maxX - fold, y: page.maxY), 18),
    (CGPoint(x: page.maxX - fold, y: page.maxY - fold), 34),
    (CGPoint(x: page.maxX, y: page.maxY - fold), 18),
])
ctx.saveGState()
ctx.addPath(pagePath)
ctx.clip()
withShadow(22, -8, 0.30) {
    ctx.addPath(foldPath)
    ctx.setFillColor(color(0xC9DDFB))
    ctx.fillPath()
}
ctx.restoreGState()
fill(foldPath, with: gradient([color(0xDCE9FF), color(0xB4CEF7)], [0, 1]),
     from: CGPoint(x: page.maxX - fold, y: page.maxY - fold), to: CGPoint(x: page.maxX - fold / 2, y: page.maxY - fold / 2))

// The "+".
let plusCenter = CGPoint(x: page.midX - 14, y: page.midY - 28)
let arm: CGFloat = 104, thickness: CGFloat = 58
let plus = CGMutablePath()
plus.addRoundedRect(in: CGRect(x: plusCenter.x - arm, y: plusCenter.y - thickness / 2, width: arm * 2, height: thickness),
                    cornerWidth: thickness / 2, cornerHeight: thickness / 2)
plus.addRoundedRect(in: CGRect(x: plusCenter.x - thickness / 2, y: plusCenter.y - arm, width: thickness, height: arm * 2),
                    cornerWidth: thickness / 2, cornerHeight: thickness / 2)
fill(plus, with: gradient([color(0x4FA8FF), color(0x1D5BE0)], [0, 1]),
     from: CGPoint(x: plusCenter.x, y: plusCenter.y + arm), to: CGPoint(x: plusCenter.x, y: plusCenter.y - arm))

// MARK: Pointer

// The classic arrow, in a 12×19 box with the tip at the origin and y pointing down.
let arrow: [(CGFloat, CGFloat)] = [(0, 0), (0, 16.4), (3.7, 12.9), (6.4, 19), (9.2, 17.8), (6.5, 11.9), (11.6, 11.9)]
let tip = CGPoint(x: 598, y: 446), scale: CGFloat = 19
let pointer = rounded(arrow.map { (CGPoint(x: tip.x + $0.0 * scale, y: tip.y - $0.1 * scale), 9) })
withShadow(30, -14, 0.50) {
    ctx.addPath(pointer)
    ctx.setLineWidth(30)
    ctx.setLineJoin(.round)
    ctx.setStrokeColor(color(0xFFFFFF))
    ctx.setFillColor(color(0xFFFFFF))
    ctx.drawPath(using: .fillStroke)
}
fill(pointer, with: gradient([color(0x3A3F4B), color(0x111318)], [0, 1]),
     from: tip, to: CGPoint(x: tip.x + 6 * scale, y: tip.y - 19 * scale))

ctx.flush()
try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

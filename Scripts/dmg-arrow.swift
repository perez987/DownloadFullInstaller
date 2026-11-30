// Draws the DMG window "background" for release.sh: a fully transparent PNG holding only an
// arrow from the app icon to the Applications link. Transparent pixels let Finder's own window
// colour show through, so the window follows Light and Dark mode.
//
// The arrow matches the one in the About This Hack DMG: a gently rising curve whose tail is a
// thick round dot and which tapers towards a solid triangular head, filled with a grey gradient
// (dark at the tail, lighter at the head).
//
// Usage: swift dmg-arrow.swift <out.png> <width> <height> <fromX> <toX> <y> <scale>
//   width, height, fromX, toX and y are in points (y from the top, like appdmg); scale is 1 or 2.
//   fromX is the centre of the tail dot, toX the tip of the head, y the height of the tip.
//
// release.sh uses the copies kept in Xcode-project/Backgrounds/. After changing the window
// layout in release.sh (WIN_W, ICON_SIZE, ICON_Y, APP_X, LINK_X), make them again with:
//   ./Scripts/release.sh backgrounds

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count == 8,
      let width = Double(args[2]), let height = Double(args[3]),
      let fromX = Double(args[4]), let toX = Double(args[5]), let y = Double(args[6]),
      let scale = Double(args[7]), width > 0, height > 0, toX > fromX, scale > 0
else {
    FileHandle.standardError.write(Data("usage: dmg-arrow.swift <out.png> <width> <height> <fromX> <toX> <y> <scale>\n".utf8))
    exit(2)
}

let pixelsWide = Int(width * scale)
let pixelsHigh = Int(height * scale)
guard let space = CGColorSpace(name: CGColorSpace.sRGB),
      let ctx = CGContext(data: nil, width: pixelsWide, height: pixelsHigh, bitsPerComponent: 8,
                          bytesPerRow: 0, space: space,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
else { exit(1) }

// Work in points with the origin at the top left, as appdmg places the icons.
ctx.scaleBy(x: scale, y: scale)
ctx.translateBy(x: 0, y: height)
ctx.scaleBy(x: 1, y: -1)
ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))

// Proportions taken from the About This Hack arrow (about 112 points long).
let length = toX - fromX
let tailWidth = 10.0                  // thickness at the tail (the round dot)
let neckWidth = 5.0                   // thickness where the shaft meets the head
let headLength = min(22.0, length * 0.2)
let headWidth = 17.0
// Quadratic curve: the tail sits a little lower than the tip and the shaft bows upwards,
// so the head points slightly down to the right.
let p0 = CGPoint(x: fromX, y: y + length * 0.06)
let p1 = CGPoint(x: fromX + length * 0.45, y: y - length * 0.11)
let tip = CGPoint(x: toX, y: y)

func point(_ t: Double) -> CGPoint {
    let u = 1 - t
    return CGPoint(x: u * u * p0.x + 2 * u * t * p1.x + t * t * tip.x,
                   y: u * u * p0.y + 2 * u * t * p1.y + t * t * tip.y)
}
func tangent(_ t: Double) -> CGPoint {
    let dx = 2 * (1 - t) * (p1.x - p0.x) + 2 * t * (tip.x - p1.x)
    let dy = 2 * (1 - t) * (p1.y - p0.y) + 2 * t * (tip.y - p1.y)
    let d = max(hypot(dx, dy), 1e-9)
    return CGPoint(x: dx / d, y: dy / d)
}

// Where the shaft ends: the point on the curve one head length back from the tip.
var tEnd = 1.0
while tEnd > 0, hypot(tip.x - point(tEnd).x, tip.y - point(tEnd).y) < headLength { tEnd -= 0.001 }

// Shaft as a filled outline that tapers from tailWidth to neckWidth, with a round tail.
let steps = 80
var left: [CGPoint] = [], right: [CGPoint] = []
for i in 0...steps {
    let t = tEnd * Double(i) / Double(steps)
    let p = point(t), d = tangent(t)
    let half = (tailWidth + (neckWidth - tailWidth) * Double(i) / Double(steps)) / 2
    left.append(CGPoint(x: p.x + d.y * half, y: p.y - d.x * half))
    right.append(CGPoint(x: p.x - d.y * half, y: p.y + d.x * half))
}
let shape = CGMutablePath()
shape.addLines(between: left + right.reversed())
shape.closeSubpath()
shape.addEllipse(in: CGRect(x: p0.x - tailWidth / 2, y: p0.y - tailWidth / 2,
                            width: tailWidth, height: tailWidth))

// Head: a triangle whose base straddles the end of the shaft, pointing along the curve.
let base = point(tEnd)
let dir = CGPoint(x: tip.x - base.x, y: tip.y - base.y)
let dirLen = max(hypot(dir.x, dir.y), 1e-9)
let n = CGPoint(x: -dir.y / dirLen, y: dir.x / dirLen)
let back = CGPoint(x: base.x - dir.x / dirLen * 1.5, y: base.y - dir.y / dirLen * 1.5) // overlap the shaft
let head = CGMutablePath()
head.move(to: CGPoint(x: back.x + n.x * headWidth / 2, y: back.y + n.y * headWidth / 2))
head.addLine(to: tip)
head.addLine(to: CGPoint(x: back.x - n.x * headWidth / 2, y: back.y - n.y * headWidth / 2))
head.closeSubpath()

// Grey gradient from tail to head, the colours of the About This Hack arrow.
let colors = [CGColor(srgbRed: 0.24, green: 0.255, blue: 0.275, alpha: 1),
              CGColor(srgbRed: 0.58, green: 0.595, blue: 0.615, alpha: 1)] as CFArray
guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) else { exit(1) }
// Shaft and head are filled one after the other: clipping to both at once would leave a hole
// where they overlap if their outlines wind in opposite directions.
for part in [shape, head] {
    ctx.saveGState()
    ctx.addPath(part)
    ctx.clip(using: .winding)
    ctx.drawLinearGradient(gradient, start: CGPoint(x: fromX - tailWidth / 2, y: y),
                           end: CGPoint(x: toX, y: y), options: [])
    ctx.restoreGState()
}

guard let image = ctx.makeImage(),
      let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: args[1]) as CFURL,
                                                 UTType.png.identifier as CFString, 1, nil)
else { exit(1) }
// DPI tells Finder the @2x image is Retina, not twice as large.
let dpi = 72 * scale
CGImageDestinationAddImage(dest, image, [kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi] as CFDictionary)
guard CGImageDestinationFinalize(dest) else { exit(1) }

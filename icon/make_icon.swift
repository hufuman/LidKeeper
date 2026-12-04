// Generates the LidKeeper app icon: swift icon/make_icon.swift <output 1024px PNG path>
// Artwork: night sky with a crescent moon; a closed laptop with warm light leaking from the gap (running with the lid closed)
import AppKit

let S: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
func grad(_ cols: [CGColor], _ locs: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: cs, colors: cols as CFArray, locations: locs)!
}

// 1. Rounded-square base (macOS icon grid: 824px body, 100px margin on each side)
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let squircle = CGPath(roundedRect: body, cornerWidth: 186, cornerHeight: 186, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: c(0x000000, 0.35))
ctx.addPath(squircle); ctx.setFillColor(c(0x1A2152)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(squircle); ctx.clip()
ctx.drawLinearGradient(grad([c(0x111637), c(0x2B3584), c(0x4B4FB0)], [0, 0.6, 1]),
                       start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

// 2. Stars
for (x, y, r, a) in [(250.0, 800.0, 7.0, 0.9), (330, 690, 4, 0.6), (430, 835, 5, 0.75), (560, 760, 3.5, 0.5),
                     (205, 640, 3.5, 0.5), (820, 560, 4, 0.55), (480, 650, 3, 0.4)] {
    ctx.setFillColor(c(0xFFFFFF, a))
    ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

// 3. Crescent moon
let moon = CGRect(x: 615, y: 655, width: 190, height: 190)
ctx.saveGState()
ctx.setShadow(offset: .zero, blur: 40, color: c(0xFFE7A3, 0.55))
ctx.beginTransparencyLayer(auxiliaryInfo: nil)
ctx.addEllipse(in: moon)
ctx.addEllipse(in: moon.offsetBy(dx: -62, dy: 46))
ctx.clip(using: .evenOdd)
ctx.setFillColor(c(0xFFE9A8)); ctx.fillEllipse(in: moon)
ctx.endTransparencyLayer()
ctx.restoreGState()

// 4. Laptop (side view, hinge on the left, lid slightly open)
let hinge = CGPoint(x: 232, y: 372)
let baseLen: CGFloat = 572, baseH: CGFloat = 46, lidLen: CGFloat = 574, lidH: CGFloat = 30
let angle: CGFloat = 8 * .pi / 180

// Shadow on the desk
ctx.setFillColor(c(0x000000, 0.28))
ctx.fillEllipse(in: CGRect(x: hinge.x - 30, y: hinge.y - baseH - 30, width: baseLen + 60, height: 40))

// Warm light in the gap (glow + wedge)
let tip = CGPoint(x: hinge.x + lidLen * cos(angle), y: hinge.y + lidLen * sin(angle))
ctx.saveGState()
ctx.drawRadialGradient(grad([c(0xFFB547, 0.75), c(0xFF8A3D, 0.25), c(0xFF8A3D, 0)], [0, 0.45, 1]),
                       startCenter: CGPoint(x: tip.x - 20, y: hinge.y + 50), startRadius: 0,
                       endCenter: CGPoint(x: tip.x - 20, y: hinge.y + 50), endRadius: 300, options: [])
let wedge = CGMutablePath()
wedge.move(to: hinge)
wedge.addLine(to: CGPoint(x: tip.x, y: hinge.y))
wedge.addLine(to: tip)
wedge.closeSubpath()
ctx.addPath(wedge); ctx.clip()
ctx.drawLinearGradient(grad([c(0xFFF3C4), c(0xFFB13D), c(0xF07A2A)], [0, 0.5, 1]),
                       start: CGPoint(x: tip.x, y: hinge.y), end: hinge, options: [])
ctx.restoreGState()

// Base
let base = CGRect(x: hinge.x, y: hinge.y - baseH, width: baseLen, height: baseH)
ctx.saveGState()
ctx.addPath(CGPath(roundedRect: base, cornerWidth: 16, cornerHeight: 16, transform: nil)); ctx.clip()
ctx.drawLinearGradient(grad([c(0xF4F6FB), c(0xB9C0D3), c(0x8A92AA)], [0, 0.55, 1]),
                       start: CGPoint(x: 0, y: base.maxY), end: CGPoint(x: 0, y: base.minY), options: [])
ctx.restoreGState()
// Green running indicator on the front edge of the base
ctx.saveGState()
ctx.setShadow(offset: .zero, blur: 18, color: c(0x5CFF9D, 0.9))
ctx.setFillColor(c(0x5CFF9D))
ctx.fillEllipse(in: CGRect(x: base.maxX - 44, y: base.midY - 7, width: 14, height: 14))
ctx.restoreGState()

// Lid
ctx.saveGState()
ctx.translateBy(x: hinge.x, y: hinge.y)
ctx.rotate(by: angle)
let lid = CGRect(x: -4, y: 0, width: lidLen + 4, height: lidH)
ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 10, color: c(0x000000, 0.3))
ctx.addPath(CGPath(roundedRect: lid, cornerWidth: 14, cornerHeight: 14, transform: nil))
ctx.setFillColor(c(0xC9CFDF)); ctx.fillPath()
ctx.setShadow(offset: .zero, blur: 0, color: nil)
ctx.addPath(CGPath(roundedRect: lid, cornerWidth: 14, cornerHeight: 14, transform: nil)); ctx.clip()
ctx.drawLinearGradient(grad([c(0xFFFFFF), c(0xD5DAE8), c(0xA3AAC0)], [0, 0.45, 1]),
                       start: CGPoint(x: 0, y: lidH), end: CGPoint(x: 0, y: 0), options: [])
ctx.restoreGState()

// Hinge
ctx.setFillColor(c(0x6E7690))
ctx.fillEllipse(in: CGRect(x: hinge.x - 14, y: hinge.y - 20, width: 30, height: 34))

ctx.restoreGState()

let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("Generated \(out)")

// Usage: make-icons <outdir>  -> <outdir>/{AppIcon,AppIcon-graphite,AppIcon-white}.icns
import AppKit

func hex(_ v: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
}

// name, gradient top, gradient bottom, glyph
let variants: [(String, UInt32, UInt32, UInt32)] = [
    ("AppIcon", 0xE63946, 0xB5121B, 0xFFFFFF),
    ("AppIcon-graphite", 0x3A3A3E, 0x161618, 0xFFFFFF),
    ("AppIcon-white", 0xFFFFFF, 0xE9E9EC, 0xC8102E),
]

// Superellipse approximates Apple's continuous corners (~185px radius at 824).
func squircle(_ r: CGRect) -> CGPath {
    let p = CGMutablePath(), n = 5.0, a = r.width / 2, steps = 360
    for i in 0...steps {
        let t = Double(i) / Double(steps) * 2 * .pi
        let c = cos(t), s = sin(t)
        let x = r.midX + a * CGFloat(copysign(pow(abs(c), 2 / n), c))
        let y = r.midY + a * CGFloat(copysign(pow(abs(s), 2 / n), s))
        i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
    }
    p.closeSubpath()
    return p
}

func draw(_ top: UInt32, _ bottom: UInt32, _ glyph: UInt32, _ k: CGFloat) {  // k: pixels per 1024 unit
    let ctx = NSGraphicsContext.current!.cgContext
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let path = squircle(body)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12 * k), blur: 28 * k,  // shadow ignores the CTM: scale it by hand
                  color: CGColor(gray: 0, alpha: 0.28))
    ctx.addPath(path); ctx.setFillColor(hex(bottom).cgColor); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(path); ctx.clip()
    let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [hex(top).cgColor, hex(bottom).cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.minY), options: [])
    ctx.restoreGState()
    // Center on the glyph's ink bounds, not the line box.
    let font = NSFont.systemFont(ofSize: 640, weight: .heavy)
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: "đ", attributes: [.font: font, .foregroundColor: hex(glyph)]))
    let b = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    ctx.textPosition = CGPoint(x: body.midX - b.midX, y: body.midY - b.midY)
    CTLineDraw(line, ctx)
}

func png(_ px: Int, _ v: (String, UInt32, UInt32, UInt32)) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    draw(v.1, v.2, v.3, CGFloat(px) / 1024)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = CommandLine.arguments[1]
let fm = FileManager.default
for v in variants {
    let set = "\(out)/\(v.0).iconset"
    try? fm.removeItem(atPath: set)
    try fm.createDirectory(atPath: set, withIntermediateDirectories: true)
    for s in [16, 32, 128, 256, 512] {
        try png(s, v).write(to: URL(fileURLWithPath: "\(set)/icon_\(s)x\(s).png"))
        try png(s * 2, v).write(to: URL(fileURLWithPath: "\(set)/icon_\(s)x\(s)@2x.png"))
    }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    p.arguments = ["-c", "icns", set, "-o", "\(out)/\(v.0).icns"]
    try p.run(); p.waitUntilExit()
    guard p.terminationStatus == 0 else { fatalError("iconutil failed for \(v.0)") }
}

// SPDX-License-Identifier: GPL-3.0-or-later
// Draws the MT76 icon: Wi-Fi arcs over the chip's name, on a blue rounded tile.
//   swift packaging/icon/make-icon.swift OUT.png  [SIZE] [--square] [--label TEXT]
//   swift packaging/icon/make-icon.swift OUT.icns
//
// --square fills the whole canvas, for places that round the corners
// themselves (GitHub's organization picture). Under 64 pixels the name can't
// be read, so the small sizes in the .icns have the arcs alone.
import AppKit

var args = Array(CommandLine.arguments.dropFirst())
let square = args.contains("--square")
args.removeAll { $0 == "--square" }
var label = "MT76x2U"
if let i = args.firstIndex(of: "--label"), i + 1 < args.count {
    label = args[i + 1]
    args.removeSubrange(i...(i + 1))
}
guard let out = args.first else { fatalError("usage: make-icon.swift OUT.png|OUT.icns [SIZE]") }

func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
}

func draw(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    // Everything below is in points of a 1024 canvas.
    let toCanvas = NSAffineTransform()
    toCanvas.scale(by: CGFloat(pixels) / 1024)
    toCanvas.concat()

    // Apple's icon grid: an 824/1024 tile with a 185/1024 corner radius.
    let inset: CGFloat = square ? 0 : 100
    let tile = NSRect(x: inset, y: inset, width: 1024 - 2 * inset, height: 1024 - 2 * inset)
    let radius: CGFloat = square ? 0 : 185
    let path = NSBezierPath(roundedRect: tile, xRadius: radius, yRadius: radius)
    if !square {
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
        shadow.shadowOffset = NSSize(width: 0, height: -10 * CGFloat(pixels) / 1024)
        shadow.shadowBlurRadius = 20 * CGFloat(pixels) / 1024
        shadow.set()
        srgb(0.15, 0.39, 0.92).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
    }
    NSGradient(starting: srgb(0.29, 0.56, 1.0), ending: srgb(0.11, 0.31, 0.85))!.draw(in: path, angle: -90)

    // From here on, in units of the tile, so both shapes have the same drawing.
    let u = tile.width / 824
    let named = pixels >= 64
    NSColor.white.set()

    // Two arcs and a dot, all centred on the dot.
    let grow: CGFloat = named ? 1 : 1.22
    let centre = NSPoint(x: 512, y: 512 + (named ? 6 : -165) * u)
    let line = 62 * u * grow
    for r in [148 * u * grow, 268 * u * grow] {
        let arc = NSBezierPath()
        arc.appendArc(withCenter: centre, radius: r, startAngle: 45, endAngle: 135)
        arc.lineWidth = line
        arc.lineCapStyle = .round
        arc.stroke()
    }
    let dot = 46 * u * grow
    NSBezierPath(ovalIn: NSRect(x: centre.x - dot, y: centre.y - dot, width: 2 * dot, height: 2 * dot)).fill()

    if named {
        // As large as fits: 640 of the tile's 824 wide, and never over 230 high.
        func text(_ size: CGFloat) -> NSAttributedString {
            NSAttributedString(string: label, attributes: [
                .font: NSFont(name: "AvenirNext-Heavy", size: size) ?? NSFont.boldSystemFont(ofSize: size),
                .foregroundColor: NSColor.white, .kern: -size * 0.02])
        }
        let size = min(230 * u, 100 * 640 * u / text(100).size().width)
        let t = text(size)
        let capHeight = (t.attribute(.font, at: 0, effectiveRange: nil) as! NSFont).capHeight
        let descent = -(t.attribute(.font, at: 0, effectiveRange: nil) as! NSFont).descender
        // The capitals are centred on a line in the lower third of the tile.
        let middle = tile.minY + 222 * u
        t.draw(with: NSRect(x: 512 - t.size().width / 2, y: middle - capHeight / 2,
                            width: t.size().width + 10, height: capHeight + descent), options: [])
    }
    return rep.representation(using: .png, properties: [:])!
}

if out.hasSuffix(".icns") {
    let set = FileManager.default.temporaryDirectory.appendingPathComponent("MT76-\(getpid()).iconset")
    try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: set) }
    for points in [16, 32, 128, 256, 512] {
        try! draw(points).write(to: set.appendingPathComponent("icon_\(points)x\(points).png"))
        try! draw(points * 2).write(to: set.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
    }
    let tool = Process()
    tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    tool.arguments = ["-c", "icns", set.path, "-o", out]
    try! tool.run()
    tool.waitUntilExit()
    precondition(tool.terminationStatus == 0, "iconutil failed")
} else {
    try! draw(args.count > 1 ? Int(args[1])! : 1024).write(to: URL(fileURLWithPath: out))
}

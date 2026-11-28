import AppKit

// Not-ProMotion icon v06: three options. A = v05 with bigger ripples, B = layered translucent glass, C = minimal four dots.
// Usage: swift icon/make_icon_v06.swift icon     (writes icon_v06a.png, icon_v06b.png, icon_v06c.png, compare_v06.png)
let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let size = 1024
let S = CGFloat(size)
let cs = CGColorSpaceCreateDeviceRGB()
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r/255, green: g/255, blue: b/255, alpha: a) }
func rrect(_ r: CGRect, _ radius: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil) }

func render(_ name: String, _ draw: (CGContext) -> Void) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw(NSGraphicsContext.current!.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(outDir)/\(name).png"))
}
func radial(_ ctx: CGContext, _ c: CGPoint, _ r: CGFloat, _ c0: CGColor, _ c1: CGColor) {
    let g = CGGradient(colorsSpace: cs, colors: [c0, c1] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: r, options: [])
}
let tile = CGRect(x: S*0.08, y: S*0.08, width: S*0.84, height: S*0.84)
let tilePath = rrect(tile, tile.width*0.2237)
let neon = [rgb(0, 225, 255), rgb(90, 180, 255), rgb(150, 130, 255), rgb(210, 110, 255)]

func tileShadow(_ ctx: CGContext, _ fill: CGColor) {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -S*0.012), blur: S*0.03, color: rgb(0, 0, 0, 0.35))
    ctx.addPath(tilePath); ctx.setFillColor(fill); ctx.fillPath()
    ctx.restoreGState()
}
func tileEdge(_ ctx: CGContext) {
    ctx.saveGState()
    ctx.addPath(tilePath); ctx.setLineWidth(S*0.005); ctx.setStrokeColor(rgb(255, 255, 255, 0.25)); ctx.strokePath()
    ctx.restoreGState()
}
func ripple(_ ctx: CGContext, _ p: CGPoint, _ col: CGColor, scale k: CGFloat, core: Bool = true) {
    radial(ctx, p, S*0.15*k, col.copy(alpha: 0.6)!, col.copy(alpha: 0)!)
    for (i, r) in [S*0.078*k, S*0.050*k].enumerated() {
        ctx.setStrokeColor(col.copy(alpha: 1 - CGFloat(i) * 0.3)!)
        ctx.setLineWidth(S*0.012*k)
        ctx.strokeEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r*2, height: r*2))
    }
    if core {
        ctx.setFillColor(rgb(255, 255, 255))
        let d = S*0.022*k
        ctx.fillEllipse(in: CGRect(x: p.x - d, y: p.y - d, width: d*2, height: d*2))
    }
}
func badge(_ ctx: CGContext, glass: Bool) {
    let bc = CGPoint(x: S*0.775, y: S*0.775), br = S*0.075
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: S*0.035, color: rgb(40, 255, 170, 0.7))
    ctx.setFillColor(glass ? rgb(40, 240, 170, 0.55) : rgb(30, 220, 150))
    ctx.fillEllipse(in: CGRect(x: bc.x - br, y: bc.y - br, width: br*2, height: br*2))
    ctx.restoreGState()
    if glass { ctx.setStrokeColor(rgb(200, 255, 235, 0.8)); ctx.setLineWidth(S*0.006); ctx.strokeEllipse(in: CGRect(x: bc.x - br, y: bc.y - br, width: br*2, height: br*2)) }
    ctx.setStrokeColor(glass ? rgb(255, 255, 255) : rgb(6, 30, 24)); ctx.setLineWidth(S*0.02); ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: bc.x - br*0.45, y: bc.y)); ctx.addLine(to: CGPoint(x: bc.x + br*0.45, y: bc.y))
    ctx.move(to: CGPoint(x: bc.x, y: bc.y - br*0.45)); ctx.addLine(to: CGPoint(x: bc.x, y: bc.y + br*0.45)); ctx.strokePath()
}
func darkBase(_ ctx: CGContext, bloom: CGFloat) {
    let base = CGGradient(colorsSpace: cs, colors: [rgb(8, 9, 20), rgb(26, 20, 64)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(base, start: CGPoint(x: S/2, y: tile.maxY), end: CGPoint(x: S/2, y: tile.minY), options: [])
    radial(ctx, CGPoint(x: S*0.18, y: S*0.88), S*0.6, rgb(0, 200, 255, 0.32*bloom), rgb(0, 200, 255, 0))
    radial(ctx, CGPoint(x: S*0.90, y: S*0.10), S*0.7, rgb(150, 60, 255, 0.45*bloom), rgb(150, 60, 255, 0))
    let sheen = CGGradient(colorsSpace: cs, colors: [rgb(255, 255, 255, 0.10), rgb(255, 255, 255, 0)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(sheen, start: CGPoint(x: S/2, y: tile.maxY), end: CGPoint(x: S/2, y: tile.midY), options: [])
}

// A: v05 with bigger ripples
render("icon_v06a") { ctx in
    tileShadow(ctx, rgb(14, 15, 30))
    ctx.saveGState(); ctx.addPath(tilePath); ctx.clip()
    darkBase(ctx, bloom: 1)
    let stand = CGGradient(colorsSpace: cs, colors: [rgb(120, 125, 160), rgb(58, 60, 90)] as CFArray, locations: [0, 1])!
    for (r, y0, y1) in [(CGRect(x: S*0.46, y: S*0.30, width: S*0.08, height: S*0.12), S*0.42, S*0.30), (CGRect(x: S*0.37, y: S*0.275, width: S*0.26, height: S*0.036), S*0.311, S*0.275)] {
        ctx.saveGState(); ctx.addPath(rrect(r, S*0.012)); ctx.clip()
        ctx.drawLinearGradient(stand, start: CGPoint(x: 0, y: y0), end: CGPoint(x: 0, y: y1), options: []); ctx.restoreGState()
    }
    let mon = CGRect(x: S*0.185, y: S*0.38, width: S*0.63, height: S*0.40)
    ctx.saveGState(); ctx.setShadow(offset: CGSize(width: 0, height: -S*0.01), blur: S*0.04, color: rgb(0, 0, 0, 0.6))
    ctx.addPath(rrect(mon, S*0.04)); ctx.setFillColor(rgb(10, 11, 26)); ctx.fillPath(); ctx.restoreGState()
    ctx.saveGState(); ctx.addPath(rrect(mon, S*0.04)); ctx.clip()
    let screen = CGGradient(colorsSpace: cs, colors: [rgb(20, 24, 58), rgb(12, 12, 32)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(screen, start: CGPoint(x: mon.minX, y: mon.maxY), end: CGPoint(x: mon.maxX, y: mon.minY), options: [])
    let pts = [CGPoint(x: S*0.295, y: S*0.52), CGPoint(x: S*0.425, y: S*0.615), CGPoint(x: S*0.575, y: S*0.615), CGPoint(x: S*0.705, y: S*0.52)]
    for (k, p) in pts.enumerated() { ripple(ctx, p, neon[k], scale: 1.0) }
    ctx.restoreGState()
    ctx.setLineWidth(S*0.006); ctx.setStrokeColor(rgb(190, 200, 255, 0.55))
    ctx.addPath(rrect(mon.insetBy(dx: S*0.003, dy: S*0.003), S*0.04)); ctx.strokePath()
    badge(ctx, glass: false)
    ctx.restoreGState(); tileEdge(ctx)
}

// B: layered translucent glass
render("icon_v06b") { ctx in
    tileShadow(ctx, rgb(20, 18, 50))
    ctx.saveGState(); ctx.addPath(tilePath); ctx.clip()
    darkBase(ctx, bloom: 1.9)
    radial(ctx, CGPoint(x: S*0.5, y: S*0.46), S*0.5, rgb(90, 90, 255, 0.35), rgb(90, 90, 255, 0))
    // glass monitor: translucent fill, bright top rim
    let mon = CGRect(x: S*0.17, y: S*0.36, width: S*0.66, height: S*0.43)
    ctx.saveGState(); ctx.setShadow(offset: CGSize(width: 0, height: -S*0.014), blur: S*0.05, color: rgb(0, 0, 20, 0.5))
    ctx.addPath(rrect(mon, S*0.05)); ctx.setFillColor(rgb(255, 255, 255, 0.10)); ctx.fillPath(); ctx.restoreGState()
    ctx.saveGState(); ctx.addPath(rrect(mon, S*0.05)); ctx.clip()
    let glass = CGGradient(colorsSpace: cs, colors: [rgb(255, 255, 255, 0.28), rgb(255, 255, 255, 0.04)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(glass, start: CGPoint(x: mon.minX, y: mon.maxY), end: CGPoint(x: mon.maxX*0.8, y: mon.minY), options: [])
    ctx.restoreGState()
    let rim = CGGradient(colorsSpace: cs, colors: [rgb(255, 255, 255, 0.95), rgb(255, 255, 255, 0.15)] as CFArray, locations: [0, 1])!
    ctx.saveGState(); ctx.addPath(rrect(mon, S*0.05)); ctx.replacePathWithStrokedPath()
    ctx.addPath(rrect(mon, S*0.05)); ctx.restoreGState()
    ctx.saveGState(); ctx.setLineWidth(S*0.012); ctx.addPath(rrect(mon, S*0.05)); ctx.replacePathWithStrokedPath(); ctx.clip()
    ctx.drawLinearGradient(rim, start: CGPoint(x: S/2, y: mon.maxY), end: CGPoint(x: S/2, y: mon.minY), options: []); ctx.restoreGState()
    // glass stand
    ctx.setFillColor(rgb(255, 255, 255, 0.22))
    ctx.addPath(rrect(CGRect(x: S*0.455, y: S*0.29, width: S*0.09, height: S*0.09), S*0.01)); ctx.fillPath()
    ctx.addPath(rrect(CGRect(x: S*0.36, y: S*0.262, width: S*0.28, height: S*0.04), S*0.02)); ctx.fillPath()
    let pts = [CGPoint(x: S*0.295, y: S*0.52), CGPoint(x: S*0.425, y: S*0.615), CGPoint(x: S*0.575, y: S*0.615), CGPoint(x: S*0.705, y: S*0.52)]
    for (k, p) in pts.enumerated() { ripple(ctx, p, neon[k], scale: 1.05) }
    badge(ctx, glass: true)
    ctx.restoreGState(); tileEdge(ctx)
}

// C: minimal, four big dots
render("icon_v06c") { ctx in
    tileShadow(ctx, rgb(14, 15, 30))
    ctx.saveGState(); ctx.addPath(tilePath); ctx.clip()
    darkBase(ctx, bloom: 1.2)
    let pts = [CGPoint(x: S*0.26, y: S*0.44), CGPoint(x: S*0.405, y: S*0.60), CGPoint(x: S*0.595, y: S*0.60), CGPoint(x: S*0.74, y: S*0.44)]
    for (k, p) in pts.enumerated() { ripple(ctx, p, neon[k], scale: 1.45) }
    // glass reflection band
    let band = CGGradient(colorsSpace: cs, colors: [rgb(255, 255, 255, 0.0), rgb(255, 255, 255, 0.07), rgb(255, 255, 255, 0.0)] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(band, start: CGPoint(x: tile.minX, y: tile.maxY), end: CGPoint(x: tile.maxX, y: tile.minY), options: [])
    ctx.restoreGState(); tileEdge(ctx)
}

// side-by-side sheet
let sheet = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1536, pixelsHigh: 512, bitsPerSample: 8, samplesPerPixel: 4,
                             hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: sheet)
NSColor(calibratedWhite: 0.93, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: 1536, height: 512).fill()
for (i, n) in ["icon_v06a", "icon_v06b", "icon_v06c"].enumerated() {
    NSImage(contentsOfFile: "\(outDir)/\(n).png")?.draw(in: NSRect(x: i*512, y: 0, width: 512, height: 512))
}
NSGraphicsContext.restoreGraphicsState()
try! sheet.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(outDir)/compare_v06.png"))

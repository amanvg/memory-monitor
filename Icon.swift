import AppKit

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
func paint(_ path: NSBezierPath, _ stops: [Int], _ angle: CGFloat = -90) {
    NSGradient(colors: stops.map { color($0) })!.draw(in: path, angle: angle)
}
func shadow(_ ink: NSColor, _ radius: CGFloat, _ offset: CGFloat, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let s = NSShadow(); s.shadowColor = ink; s.shadowBlurRadius = radius * scale; s.shadowOffset = NSSize(width: 0, height: offset * scale); s.set()
    draw(); NSGraphicsContext.restoreGraphicsState()
}
func tile(_ inset: CGFloat) -> NSBezierPath {
    let r = 188 - inset * 0.75
    return NSBezierPath(roundedRect: NSRect(x: 100+inset,y: 100+inset,width: 824-2*inset,height: 824-2*inset), xRadius: r,yRadius: r)
}
func lens(_ r: CGFloat) -> NSBezierPath {
    NSBezierPath(ovalIn: NSRect(x: 464-r,y: 561-r,width: 2*r,height: 2*r))
}
func stroke(_ path: NSBezierPath, _ width: CGFloat, _ ink: NSColor) {
    path.lineWidth = width; path.lineCapStyle = .round; path.lineJoinStyle = .round; ink.setStroke(); path.stroke()
}
var scale: CGFloat = 1
func render(_ size: Int, _ file: String) throws {
    scale = CGFloat(size)/1024
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil,pixelsWide: size,pixelsHigh: size,bitsPerSample: 8,samplesPerPixel: 4,hasAlpha: true,isPlanar: false,colorSpaceName: .deviceRGB,bytesPerRow: 0,bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: scale,y: scale)
    shadow(color(0x000000,0.44), 23,-12) { paint(tile(0),[0x9daab8,0x4b5666,0x1c222b,0x505763]) }
    paint(tile(8),[0x121820,0x05080f]); paint(tile(15),[0x314254,0x152230,0x090f19],-68)
    ctx.saveGState(); tile(16).addClip()
    NSGradient(colors:[color(0x00d5cb,0.22),color(0x00cfd3,0)])!.draw(fromCenter:NSPoint(x:460,y:556),radius:0,toCenter:NSPoint(x:460,y:556),radius:440,options:[])
    if size >= 64 {
        let grid = NSBezierPath()
        for k in -6...6 {
            let n = CGFloat(k)*64
            grid.move(to:NSPoint(x:464+n,y:90)); grid.line(to:NSPoint(x:464+n,y:930))
            grid.move(to:NSPoint(x:90,y:561+n)); grid.line(to:NSPoint(x:930,y:561+n))
        }
        stroke(grid,2,color(0x8eeaff,0.10))
    }
    ctx.restoreGState()
    let handle = NSBezierPath(roundedRect:NSRect(x:-57,y:-65,width:114,height:265),xRadius:56,yRadius:56)
    var transform = AffineTransform(); transform.translate(x:759,y:266); transform.rotate(byDegrees:45); handle.transform(using:transform)
    shadow(color(0x000000,0.68),20,-13) { paint(handle,[0x354654,0xd6ebf5,0x93abbf,0x435669,0x253340],45) }
    shadow(color(0x000000,0.7),24,-12) { paint(lens(274),[0xffffff,0x94b4c7,0x46596c,0xadc6ce,0x516578],-58) }
    paint(lens(268),[0xf6ffff,0xbfd6dc,0x6e859d,0xe1f3f5,0x8399af],-115)
    let radius: CGFloat = size <= 32 ? 222 : 236
    paint(lens(radius+8),[0x354858,0x152b36,0xf4ffff],-67)
    paint(lens(radius),[0x0b313e,0x061520,0x08313a],-75)
    ctx.saveGState(); lens(radius).addClip()
    if size >= 64 {
        let grid = NSBezierPath()
        for k in -3...3 {
            let n = CGFloat(k)*68
            grid.move(to:NSPoint(x:464+n,y:320)); grid.line(to:NSPoint(x:464+n,y:810))
            grid.move(to:NSPoint(x:220,y:561+n)); grid.line(to:NSPoint(x:710,y:561+n))
        }
        stroke(grid,2.5,color(0x6ffde2,0.19))
    }
    let pulse = NSBezierPath(); pulse.move(to:NSPoint(x:190,y:549))
    for (x,y) in [(337,549),(371,605),(408,477),(471,704),(526,423),(575,578),(602,549),(740,549)] { pulse.line(to:NSPoint(x:x,y:y)) }
    let width: CGFloat = size <= 32 ? 47 : 29
    shadow(color(0x00ffad),31,0) { stroke(pulse,width+3,color(0x04efad)) }
    stroke(pulse,width,color(0x5dffc3))
    if size > 48 { stroke(pulse,9,color(0xc6ffe5,0.65)) }
    let glint = NSBezierPath(ovalIn:NSRect(x:105,y:615,width:635,height:240))
    NSGradient(colors:[color(0xe3ffff,0.21),color(0x9cffff,0.025)])!.draw(in:glint,angle:-70)
    ctx.restoreGState(); NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file))
}
let folder = "AppLens.iconset"
try FileManager.default.createDirectory(atPath:folder,withIntermediateDirectories:true)
for points in [16,32,128,256,512] {
    for factor in [1,2] {
        let suffix = factor == 2 ? "@2x" : ""
        try render(points*factor,"\(folder)/icon_\(points)x\(points)\(suffix).png")
    }
}

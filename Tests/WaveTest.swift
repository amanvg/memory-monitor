import AppKit
@main struct WaveTest {
    static func main() {
        let states: [(Int32, NSColor)] = [(1,.systemGreen), (2,.systemYellow), (4,.systemRed)]
        for (level, color) in states {
            precondition(pressureColor(level) == color)
            let image = pressureWave(level)
            precondition(!image.isTemplate)
            let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
            let pixels = (0..<bitmap.pixelsWide).flatMap { x in (0..<bitmap.pixelsHigh).compactMap { y in bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) } }
            let solid = pixels.filter { $0.alphaComponent > 0.85 }
            precondition(!solid.isEmpty)
            let c = solid[0]
            print(level, c.redComponent, c.greenComponent, c.blueComponent)
            switch level {
            case 1: precondition(c.greenComponent > c.redComponent)
            case 2: precondition(c.redComponent > 0.7 && c.greenComponent > 0.6)
            default: precondition(c.redComponent > 0.7 && c.greenComponent < 0.5)
            }
        }
    }
}

import AppKit

func pressureColor(_ level: Int32?) -> NSColor {
    switch level {
    case 1: return .systemGreen
    case 2: return .systemYellow
    case 4: return .systemRed
    default: return .secondaryLabelColor
    }
}

func pressureWave(_ level: Int32?) -> NSImage {
    let symbol = NSImage(systemSymbolName: "waveform.path.ecg", accessibilityDescription: "Memory Monitor")!
        .withSymbolConfiguration(.init(pointSize: 14, weight: .semibold))!
    guard level != nil else { return symbol }
    let color = pressureColor(level)
    let image = NSImage(size: symbol.size, flipped: false) { bounds in
        symbol.draw(in: bounds)
        color.setFill()
        bounds.fill(using: .sourceAtop)
        return true
    }
    image.isTemplate = false
    return image
}

import AppKit

@main enum Icon {
    static func main() throws {
        guard let art = NSImage(contentsOfFile: CommandLine.arguments[1]) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let root = URL(fileURLWithPath: CommandLine.arguments[2])
        for base in [16, 32, 128, 256, 512] {
            for factor in [1, 2] {
                let suffix = factor == 2 ? "@2x" : ""
                let file = root.appendingPathComponent("icon_\(base)x\(base)\(suffix).png")
                try render(art, pixels: base * factor).write(to: file)
            }
        }
    }

    private static func render(_ art: NSImage, pixels: Int) -> Data {
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        bitmap.size = NSSize(width: 256, height: 256)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGraphicsContext.current?.imageInterpolation = .high
        art.draw(in: NSRect(x: 25, y: 25, width: 206, height: 206))
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:])!
    }
}

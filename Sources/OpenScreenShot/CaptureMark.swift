import AppKit

/// A simplified glass mark for the 16-point status item.
enum CaptureMark {
    static func draw(in rect: CGRect, dark: Bool, highContrast: Bool) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: rect.midX, y: rect.midY)
        let scale = min(rect.width, rect.height) / 16
        context.scaleBy(x: scale, y: scale)
        let corner = CGMutablePath()
        corner.move(to: CGPoint(x: -6.5, y: -2.5))
        corner.addArc(tangent1End: CGPoint(x: -6.5, y: 6.5), tangent2End: CGPoint(x: 2.5, y: 6.5), radius: 3.4)
        corner.addLine(to: CGPoint(x: 2.5, y: 6.5))
        let stroke = corner.copy(strokingWithWidth: 2.5, lineCap: .round, lineJoin: .round, miterLimit: 1)
        let colors: [[Int]] = dark
            ? [[0x5eaaff, 0x47ffdd, 0xafa6ff], [0xf495ff, 0xffbd6a, 0xff74be]]
            : [[0x2444cb, 0x007f93, 0x176be2], [0x9022d3, 0xe04a22, 0xc81384]]

        for stops in colors {
            context.addPath(stroke)
            if highContrast {
                context.setFillColor(dark ? NSColor.white.cgColor : NSColor.black.cgColor)
                context.fillPath()
            } else {
                let palette = stops.map { rgb in
                    CGColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
                            blue: CGFloat(rgb & 255) / 255, alpha: 1)
                }
                let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                          colors: palette as CFArray, locations: nil)!
                context.saveGState()
                context.clip()
                context.drawLinearGradient(gradient, start: CGPoint(x: -6.5, y: -2.5), end: CGPoint(x: 2.5, y: 6.5),
                                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                context.addPath(stroke)
                context.setLineWidth(0.7)
                context.setStrokeColor(CGColor(gray: 1, alpha: dark ? 0.48 : 0.38))
                context.strokePath()
                context.restoreGState()
            }
            context.scaleBy(x: -1, y: -1)
        }
    }
}

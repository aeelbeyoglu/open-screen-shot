import AppKit

/// A drag in display-local points. Keep the pointer separate from the constrained corner
/// so changing a modifier does not lose the original anchor.
struct AreaDrag {
    private(set) var anchor: CGPoint
    private(set) var corner: CGPoint
    private(set) var rect: CGRect
    private var pointer: CGPoint
    private var lockedX: Bool?
    private var lockedPoint: CGPoint
    private var shortcutModifiers: NSEvent.ModifierFlags
    var moving = false

    init(at point: CGPoint, flags: NSEvent.ModifierFlags = []) {
        shortcutModifiers = flags.contains(.control) ? flags.intersection([.shift, .option]) : []
        let p = CGPoint(x: point.x.rounded(), y: point.y.rounded())
        anchor = p
        corner = p
        pointer = p
        lockedPoint = p
        rect = CGRect(origin: p, size: .zero)
    }

    mutating func update(to point: CGPoint, in bounds: CGRect, flags pressed: NSEvent.ModifierFlags) {
        // A quick drag can start before the capture shortcut has been released.
        shortcutModifiers.formIntersection(pressed)
        let flags = pressed.subtracting(shortcutModifiers)
        let p = CGPoint(x: max(bounds.minX, min(bounds.maxX, point.x.rounded())),
                        y: max(bounds.minY, min(bounds.maxY, point.y.rounded())))
        defer { pointer = p }
        if moving {
            let dx = min(max(p.x - pointer.x, bounds.minX - rect.minX), bounds.maxX - rect.maxX)
            let dy = min(max(p.y - pointer.y, bounds.minY - rect.minY), bounds.maxY - rect.maxY)
            anchor.x += dx
            anchor.y += dy
            corner.x += dx
            corner.y += dy
            rect = rect.offsetBy(dx: dx, dy: dy)
            lockedX = nil
            return
        }
        var next = p
        if flags.contains(.shift), !rect.isEmpty {
            if lockedX == nil, p != pointer {
                lockedX = abs(p.x - pointer.x) <= abs(p.y - pointer.y)
                lockedPoint = corner
            }
            if lockedX == true { next.x = lockedPoint.x }
            if lockedX == false { next.y = lockedPoint.y }
        } else {
            lockedX = nil
        }
        corner = next
        var opposite = anchor
        if flags.contains(.option) {
            opposite = CGPoint(x: 2 * anchor.x - next.x, y: 2 * anchor.y - next.y)
        }
        rect = Region.clip(opposite, next, in: bounds)
    }
}

@MainActor enum AreaOverlay {
    static let crosshair: NSCursor = {
        let image = NSImage(size: NSSize(width: 26, height: 26), flipped: false) { _ in
            let lines = NSBezierPath()
            lines.move(to: CGPoint(x: 1.5, y: 13))
            lines.line(to: CGPoint(x: 24.5, y: 13))
            lines.move(to: CGPoint(x: 13, y: 1.5))
            lines.line(to: CGPoint(x: 13, y: 24.5))
            let center = NSBezierPath(ovalIn: CGRect(x: 8, y: 8, width: 10, height: 10))
            NSColor.white.withAlphaComponent(0.3).setStroke()
            lines.lineWidth = 3
            lines.stroke()
            NSColor(white: 0.5, alpha: 0.32).setFill()
            center.fill()
            center.stroke()
            NSColor.black.setStroke()
            lines.lineWidth = 1
            lines.stroke()
            return true
        }
        return NSCursor(image: image, hotSpot: NSPoint(x: 13, y: 13))
    }()

    static let camera: NSCursor = {
        let image = NSImage(size: NSSize(width: 26, height: 24), flipped: false) { _ in
            let shape = NSBezierPath()
            shape.move(to: CGPoint(x: 6, y: 2))
            shape.appendArc(withCenter: CGPoint(x: 20, y: 5), radius: 3, startAngle: 270, endAngle: 360)
            shape.appendArc(withCenter: CGPoint(x: 20, y: 12.5), radius: 3, startAngle: 0, endAngle: 90)
            shape.line(to: CGPoint(x: 18.5, y: 15.5))
            shape.line(to: CGPoint(x: 16.5, y: 18))
            shape.line(to: CGPoint(x: 9.5, y: 18))
            shape.line(to: CGPoint(x: 7.5, y: 15.5))
            shape.appendArc(withCenter: CGPoint(x: 6, y: 12.5), radius: 3, startAngle: 90, endAngle: 180)
            shape.appendArc(withCenter: CGPoint(x: 6, y: 5), radius: 3, startAngle: 180, endAngle: 270)
            shape.close()
            shape.lineJoinStyle = .round
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
            shadow.shadowBlurRadius = 2
            shadow.shadowOffset = NSSize(width: 0, height: -1.5)
            shadow.set()
            NSColor.white.setStroke()
            shape.lineWidth = 2
            shape.stroke()
            NSGraphicsContext.restoreGraphicsState()
            NSColor.black.setFill()
            shape.fill()
            NSColor.white.setStroke()
            let lens = NSBezierPath(ovalIn: CGRect(x: 9, y: 5.5, width: 8, height: 8))
            lens.lineWidth = 2
            lens.stroke()
            return true
        }
        return NSCursor(image: image, hotSpot: NSPoint(x: 13, y: 12))
    }()

    static func badge(for rect: CGRect, at corner: CGPoint, width: CGFloat, in bounds: CGRect) -> CGRect {
        let height: CGFloat = 16
        let right = corner.x >= rect.midX
        let down = corner.y >= rect.midY
        var x = right ? corner.x + 7 : corner.x - width - 6
        var y = down ? corner.y + 7 : corner.y - height - 7
        if x + width > bounds.maxX { x = corner.x - width - 3 }
        if x < bounds.minX { x = corner.x + 7 }
        if y + height > bounds.maxY { y = corner.y - height - 7 }
        if y < bounds.minY { y = corner.y + 7 }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    static func draw(_ rect: CGRect, corner: CGPoint, in bounds: CGRect) {
        NSColor(white: 0.5, alpha: 0.22).setFill()
        rect.fill(using: .sourceOver)
        NSColor.white.setStroke()
        let outline = NSBezierPath(rect: rect)
        outline.lineWidth = 1
        outline.stroke()

        let text = "\(Int(rect.width)) × \(Int(rect.height))" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9.5, weight: .regular),
            .foregroundColor: NSColor.white
        ]
        let size = text.size(withAttributes: attributes)
        let box = badge(for: rect, at: corner, width: ceil(size.width) + 10, in: bounds)
        NSColor(white: 0.225, alpha: 0.81).setFill()
        NSBezierPath(roundedRect: box, xRadius: 6, yRadius: 6).fill()
        text.draw(at: CGPoint(x: box.minX + 5, y: box.minY + 2), withAttributes: attributes)
    }
}

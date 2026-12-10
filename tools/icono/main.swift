import AppKit

// Genera el icono de la app (AppIcon.iconset) con el búho a color.
// Uso: icono <carpeta.iconset>

func drawIcon(size s: CGFloat) {
    let u = s / 1024
    // Fondo: "squircle" estándar de macOS (824 pt con margen de 100)
    let bg = NSRect(x: 100*u, y: 100*u, width: 824*u, height: 824*u)
    let bgPath = NSBezierPath(roundedRect: bg, xRadius: 185*u, yRadius: 185*u)
    NSGradient(starting: NSColor(red: 0.16, green: 0.22, blue: 0.42, alpha: 1),
               ending: NSColor(red: 0.05, green: 0.08, blue: 0.18, alpha: 1))!
        .draw(in: bgPath, angle: -90)

    // Luna creciente y estrellas
    NSGraphicsContext.saveGraphicsState()
    let notInner = NSBezierPath(rect: bg)
    notInner.appendOval(in: NSRect(x: 722*u, y: 812*u, width: 100*u, height: 100*u))
    notInner.windingRule = .evenOdd
    notInner.addClip()
    NSColor(red: 1, green: 0.93, blue: 0.7, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: 690*u, y: 785*u, width: 105*u, height: 105*u)).fill()
    NSGraphicsContext.restoreGraphicsState()
    NSColor(white: 1, alpha: 0.85).setFill()
    for (x, y, r) in [(250.0, 790.0, 9.0), (330, 860, 6), (520, 870, 7), (200, 640, 5), (840, 520, 6)] {
        NSBezierPath(ovalIn: NSRect(x: (x-r)*u, y: (y-r)*u, width: 2*r*u, height: 2*r*u)).fill()
    }

    // Búho: la silueta de 18×18 escalada y centrada
    let k = 36 * u
    let t = NSAffineTransform()
    t.translateX(by: 512*u - 9*k, yBy: 180*u)
    t.scale(by: k)
    let body = owlBodyPath()
    body.transform(using: t as AffineTransform)
    NSGradient(starting: NSColor(red: 0.98, green: 0.70, blue: 0.30, alpha: 1),
               ending: NSColor(red: 0.85, green: 0.45, blue: 0.15, alpha: 1))!
        .draw(in: body, angle: -90)

    func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: 512*u + (x - 9)*k, y: 180*u + y*k) }

    // Barriga
    NSColor(red: 1, green: 0.86, blue: 0.6, alpha: 1).setFill()
    let belly = NSBezierPath(ovalIn: NSRect(origin: p(5.2, 1.4), size: NSSize(width: 7.6*k, height: 5.6*k)))
    belly.fill()

    // Ojos
    for cx in [6.3, 11.7] {
        NSColor.white.setFill()
        NSBezierPath(ovalIn: NSRect(origin: p(cx - 2.5, 7.9), size: NSSize(width: 5*k, height: 5*k))).fill()
        NSColor(red: 0.08, green: 0.1, blue: 0.2, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(origin: p(cx - 1.2, 9.1), size: NSSize(width: 2.4*k, height: 2.4*k))).fill()
        NSColor.white.setFill()
        NSBezierPath(ovalIn: NSRect(origin: p(cx - 0.2, 10.4), size: NSSize(width: 0.7*k, height: 0.7*k))).fill()
    }

    // Pico
    NSColor(red: 0.55, green: 0.28, blue: 0.1, alpha: 1).setFill()
    let beak = NSBezierPath()
    beak.move(to: p(8.0, 7.7)); beak.line(to: p(10.0, 7.7)); beak.line(to: p(9.0, 5.6)); beak.close()
    beak.fill()
}

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        drawIcon(size: CGFloat(px))
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(base)x\(base)" + (scale == 2 ? "@2x" : "") + ".png"
        try rep.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name))
    }
}

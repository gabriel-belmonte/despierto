import AppKit

/// Búho de 18×18 pt para la barra de menús: ojos abiertos = activo, cerrados = inactivo.
/// `filled`: cuerpo relleno, con ojos y pico recortados (transparentes).
func owlImage(awake: Bool, filled: Bool = false) -> NSImage {
    // Se dibuja en mapas de bits propios (1x, 2x y 3x) para que los recortes
    // transparentes no "agujereen" lo que haya detrás del icono.
    let image = NSImage(size: NSSize(width: 18, height: 18))
    for scale in [1, 2, 3] {
        let px = 18 * scale
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let ctx = NSGraphicsContext(bitmapImageRep: rep) else { continue }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        ctx.cgContext.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        drawOwl(in: ctx, awake: awake, filled: filled)
        NSGraphicsContext.restoreGraphicsState()
        rep.size = NSSize(width: 18, height: 18)
        image.addRepresentation(rep)
    }
    image.isTemplate = true
    image.accessibilityDescription = awake ? "Activo" : "Inactivo"
    return image
}

private func drawOwl(in ctx: NSGraphicsContext, awake: Bool, filled: Bool) {
        NSColor.black.set()

        let body = owlBodyPath()
        body.lineWidth = 1.3
        body.lineJoinStyle = .round
        if filled { body.fill() }
        body.stroke()

        // En la versión rellena, ojos y pico se "recortan" del cuerpo.
        let cut: NSCompositingOperation = filled ? .destinationOut : .sourceOver

        for cx in [6.4, 11.6] {
            if awake {
                if filled {
                    ctx.compositingOperation = cut
                    NSBezierPath(ovalIn: NSRect(x: cx - 2.3, y: 8.1, width: 4.6, height: 4.6)).fill()
                    ctx.compositingOperation = .sourceOver
                } else {
                    let eye = NSBezierPath(ovalIn: NSRect(x: cx - 2.2, y: 8.2, width: 4.4, height: 4.4))
                    eye.lineWidth = 1.1
                    eye.stroke()
                }
                NSBezierPath(ovalIn: NSRect(x: cx - 1.0, y: 9.4, width: 2.0, height: 2.0)).fill()
            } else {
                let lid = NSBezierPath()
                lid.move(to: NSPoint(x: cx - 2.0, y: 10.6))
                lid.curve(to: NSPoint(x: cx + 2.0, y: 10.6),
                          controlPoint1: NSPoint(x: cx - 1.0, y: 9.0), controlPoint2: NSPoint(x: cx + 1.0, y: 9.0))
                lid.lineWidth = filled ? 1.4 : 1.2
                lid.lineCapStyle = .round
                ctx.compositingOperation = cut
                lid.stroke()
                ctx.compositingOperation = .sourceOver
            }
        }

        // Pico
        let beak = NSBezierPath()
        beak.move(to: NSPoint(x: 8.0, y: 7.7))
        beak.line(to: NSPoint(x: 10.0, y: 7.7))
        beak.line(to: NSPoint(x: 9.0, y: 5.5))
        beak.close()
        ctx.compositingOperation = cut
        beak.fill()
        ctx.compositingOperation = .sourceOver
}

/// Silueta del búho (cuerpo con dos penachos) en un lienzo de 18×18.
func owlBodyPath() -> NSBezierPath {
    // Cuerpo con dos orejas (penachos)
    let body = NSBezierPath()
    body.move(to: NSPoint(x: 4.5, y: 1.5))
    body.curve(to: NSPoint(x: 2.8, y: 11.5),
               controlPoint1: NSPoint(x: 2.6, y: 4), controlPoint2: NSPoint(x: 2.4, y: 8.5))
    body.line(to: NSPoint(x: 3.6, y: 16.5))
    body.line(to: NSPoint(x: 6.8, y: 14.2))
    body.curve(to: NSPoint(x: 11.2, y: 14.2),
               controlPoint1: NSPoint(x: 8.2, y: 14.8), controlPoint2: NSPoint(x: 9.8, y: 14.8))
    body.line(to: NSPoint(x: 14.4, y: 16.5))
    body.line(to: NSPoint(x: 15.2, y: 11.5))
    body.curve(to: NSPoint(x: 13.5, y: 1.5),
               controlPoint1: NSPoint(x: 15.6, y: 8.5), controlPoint2: NSPoint(x: 15.4, y: 4))
    body.curve(to: NSPoint(x: 4.5, y: 1.5),
               controlPoint1: NSPoint(x: 10.5, y: 0.6), controlPoint2: NSPoint(x: 7.5, y: 0.6))
    body.close()
    return body
}

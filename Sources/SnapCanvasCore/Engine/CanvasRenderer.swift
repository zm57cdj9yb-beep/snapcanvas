import CoreGraphics
import CoreImage
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

public struct CanvasLayout: Equatable, Sendable {
    public let canvasWidth: Int
    public let canvasHeight: Int
    /// Screenshot frame rect in top-left normalized coordinates [0..1] of the full output canvas.
    public let imageNormalizedRect: CGRect
    /// Screenshot frame rect in CoreGraphics bottom-left pixel coordinates.
    public let imagePixelRect: CGRect
}

public final class CanvasRenderer: @unchecked Sendable {
    private let colorSpace = CGColorSpaceCreateDeviceRGB()
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    public init() {}

    /// Computes exact pixel layout and normalized image frame inside the padded studio canvas.
    public func computeLayout(sourceWidth: Int, sourceHeight: Int, style: BackdropStyle) -> CanvasLayout {
        let srcW = Double(max(1, sourceWidth))
        let srcH = Double(max(1, sourceHeight))
        let pad = style.preset.isTransparent ? 0.0 : max(0.0, style.padding)

        var canvasW = srcW + pad * 2.0
        var canvasH = srcH + pad * 2.0

        if let targetRatio = style.aspect.ratio {
            let currentRatio = canvasW / max(1.0, canvasH)
            if currentRatio < targetRatio {
                canvasW = canvasH * targetRatio
            } else {
                canvasH = canvasW / targetRatio
            }
        }

        let cw = max(2, Int(round(canvasW)))
        let ch = max(2, Int(round(canvasH)))

        let imgX = (Double(cw) - srcW) * 0.5
        let imgYBottom = (Double(ch) - srcH) * 0.5
        let imgYTop = (Double(ch) - srcH) * 0.5

        let pixelRect = CGRect(x: imgX, y: imgYBottom, width: srcW, height: srcH)
        let normRect = CGRect(
            x: imgX / Double(cw),
            y: imgYTop / Double(ch),
            width: srcW / Double(cw),
            height: srcH / Double(ch)
        )

        return CanvasLayout(
            canvasWidth: cw,
            canvasHeight: ch,
            imageNormalizedRect: normRect,
            imagePixelRect: pixelRect
        )
    }

    /// Renders source image + all annotations (including real CIPixellate redactions) + studio backdrop.
    public func render(
        sourceImage: CGImage,
        style: BackdropStyle,
        annotations: [AnnotationItem],
        draftAnnotation: AnnotationItem? = nil
    ) -> CGImage? {
        let allItems = draftAnnotation.map { annotations + [$0] } ?? annotations
        let annotatedSource = renderAnnotatedSource(sourceImage, annotations: allItems) ?? sourceImage

        let layout = computeLayout(sourceWidth: annotatedSource.width, sourceHeight: annotatedSource.height, style: style)
        let w = layout.canvasWidth
        let h = layout.canvasHeight

        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            return nil
        }

        ctx.interpolationQuality = .high
        let fullRect = CGRect(x: 0, y: 0, width: w, height: h)

        // 1. Studio backdrop gradient (unless transparent)
        if !style.preset.isTransparent {
            let preset = style.preset
            let colors = [preset.topLeading.cgColor, preset.bottomTrailing.cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
                ctx.drawLinearGradient(
                    grad,
                    start: CGPoint(x: 0, y: CGFloat(h)),
                    end: CGPoint(x: CGFloat(w), y: 0),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }
            let glowEnd = CGColor(colorSpace: colorSpace, components: [preset.glow.r, preset.glow.g, preset.glow.b, 0.0])!
            if let rad = CGGradient(colorsSpace: colorSpace, colors: [preset.glow.cgColor, glowEnd] as CFArray, locations: [0.0, 1.0]) {
                let c = CGPoint(x: CGFloat(w) * 0.24, y: CGFloat(h) * 0.80)
                ctx.drawRadialGradient(rad, startCenter: c, startRadius: 0, endCenter: c, endRadius: CGFloat(max(w, h)) * 0.65, options: [])
            }
        } else {
            ctx.clear(fullRect)
        }

        let frameRect = layout.imagePixelRect
        let radius = CGFloat(style.preset.isTransparent ? 0.0 : style.cornerRadius)
        let roundedPath = CGPath(roundedRect: frameRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

        // 2. Soft drop shadow
        if !style.preset.isTransparent && style.shadowIntensity > 0.01 {
            ctx.saveGState()
            let blur = CGFloat(46.0 * style.shadowIntensity)
            let shadowColor = CGColor(colorSpace: colorSpace, components: [0, 0, 0, min(0.75, style.shadowIntensity * 0.78)])!
            ctx.setShadow(offset: CGSize(width: 0, height: -20), blur: blur, color: shadowColor)
            ctx.addPath(roundedPath)
            ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.05, 0.06, 0.08, 1.0])!)
            ctx.fillPath()
            ctx.restoreGState()
        }

        // 3. Draw annotated screenshot clipped to rounded corners
        ctx.saveGState()
        ctx.addPath(roundedPath)
        ctx.clip()
        ctx.draw(annotatedSource, in: frameRect)
        ctx.restoreGState()

        // 4. Crisp 1px inner border highlight when backdrop is enabled
        if !style.preset.isTransparent {
            ctx.saveGState()
            ctx.addPath(roundedPath)
            ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.20])!)
            ctx.setLineWidth(1.5)
            ctx.strokePath()
            ctx.restoreGState()
        }

        return ctx.makeImage()
    }

    /// Renders all annotations directly onto the source image coordinate space.
    private func renderAnnotatedSource(_ source: CGImage, annotations: [AnnotationItem]) -> CGImage? {
        guard !annotations.isEmpty else { return source }
        let w = source.width
        let h = source.height
        let wf = Double(w)
        let hf = Double(h)

        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            return nil
        }

        ctx.interpolationQuality = .high
        ctx.draw(source, in: CGRect(x: 0, y: 0, width: w, height: h))

        // Pass 1: Pixelate/Redact regions (using real CIPixellate)
        let redactions = annotations.filter { $0.tool == .pixelate }
        if !redactions.isEmpty {
            let baseCI = CIImage(cgImage: source)
            for item in redactions {
                let r = pixelRect(from: item.rect, width: wf, height: hf)
                guard r.width >= 4 && r.height >= 4 else { continue }
                let scale = max(8.0, item.pixelateScale * (wf / 1400.0))
                let filter = CIFilter(name: "CIPixellate")
                filter?.setValue(baseCI.clampedToExtent(), forKey: kCIInputImageKey)
                filter?.setValue(scale, forKey: kCIInputScaleKey)
                if let outCI = filter?.outputImage?.cropped(to: r),
                   let pixCG = ciContext.createCGImage(outCI, from: r) {
                    ctx.saveGState()
                    let clip = CGPath(roundedRect: r, cornerWidth: 6, cornerHeight: 6, transform: nil)
                    ctx.addPath(clip)
                    ctx.clip()
                    ctx.draw(pixCG, in: r)
                    ctx.restoreGState()

                    ctx.saveGState()
                    ctx.addPath(clip)
                    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.25])!)
                    ctx.setLineWidth(1.5)
                    ctx.strokePath()
                    ctx.restoreGState()
                }
            }
        }

        // Pass 2: Spotlights (dim outside focus rect)
        let spotlights = annotations.filter { $0.tool == .spotlight }
        if !spotlights.isEmpty {
            ctx.saveGState()
            let maskPath = CGMutablePath()
            maskPath.addRect(CGRect(x: 0, y: 0, width: w, height: h))
            for item in spotlights {
                let r = pixelRect(from: item.rect, width: wf, height: hf)
                if r.width >= 6 && r.height >= 6 {
                    maskPath.addRoundedRect(in: r, cornerWidth: 10, cornerHeight: 10)
                }
            }
            ctx.addPath(maskPath)
            ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.56])!)
            ctx.fillPath(using: .evenOdd)
            ctx.restoreGState()

            for item in spotlights {
                let r = pixelRect(from: item.rect, width: wf, height: hf)
                if r.width >= 6 && r.height >= 6 {
                    ctx.saveGState()
                    ctx.addPath(CGPath(roundedRect: r, cornerWidth: 10, cornerHeight: 10, transform: nil))
                    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.72])!)
                    ctx.setLineWidth(2.5)
                    ctx.strokePath()
                    ctx.restoreGState()
                }
            }
        }

        // Pass 3: Vector overlays (highlighter, boxes, arrows, text, counters)
        let scaleUnit = max(0.8, wf / 1400.0)
        for item in annotations {
            switch item.tool {
            case .pixelate, .spotlight:
                continue

            case .highlighter:
                let r = pixelRect(from: item.rect, width: wf, height: hf)
                guard r.width >= 4 && r.height >= 4 else { continue }
                ctx.saveGState()
                let c = CGColor(colorSpace: colorSpace, components: [item.color.r, item.color.g, item.color.b, 0.36])!
                ctx.setFillColor(c)
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: 6, cornerHeight: 6, transform: nil))
                ctx.fillPath()
                ctx.restoreGState()

            case .rectangle:
                let r = pixelRect(from: item.rect, width: wf, height: hf)
                guard r.width >= 4 && r.height >= 4 else { continue }
                ctx.saveGState()
                ctx.setShadow(offset: CGSize(width: 0, height: -3), blur: 10, color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.35])!)
                ctx.setStrokeColor(item.color.cgColor)
                ctx.setLineWidth(CGFloat(item.strokeWidth * scaleUnit))
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: 10, cornerHeight: 10, transform: nil))
                ctx.strokePath()
                ctx.restoreGState()

            case .arrow:
                let p1 = pixelPoint(item.start, width: wf, height: hf)
                let p2 = pixelPoint(item.end, width: wf, height: hf)
                let dx = p2.x - p1.x
                let dy = p2.y - p1.y
                let dist = hypot(dx, dy)
                guard dist >= 10 else { continue }
                drawArrow(ctx, from: p1, to: p2, color: item.color.cgColor, width: CGFloat(item.strokeWidth * scaleUnit))

            case .counter:
                let center = pixelPoint(item.start, width: wf, height: hf)
                let radius = CGFloat(20.0 * scaleUnit)
                drawCounterBadge(ctx, center: center, radius: radius, number: item.stepNumber, fill: item.color.cgColor)

            case .text:
                let pt = pixelPoint(item.start, width: wf, height: hf)
                drawTextCallout(ctx, at: pt, text: item.text, fill: item.color.cgColor, scale: scaleUnit)
            }
        }

        return ctx.makeImage()
    }

    public func encodePNG(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    public func encodeJPEG(_ image: CGImage, quality: Double = 0.92) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        let props = [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
        CGImageDestinationAddImage(dest, image, props)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    // MARK: - Helpers

    private func pixelPoint(_ p: NormPoint, width: Double, height: Double) -> CGPoint {
        // NormPoint is top-left [0..1]; CoreGraphics is bottom-left
        CGPoint(x: p.x * width, y: (1.0 - p.y) * height)
    }

    private func pixelRect(from r: NormRect, width: Double, height: Double) -> CGRect {
        let px = r.x * width
        let pw = r.width * width
        let ph = r.height * height
        let py = (1.0 - (r.y + r.height)) * height
        return CGRect(x: px, y: py, width: pw, height: ph)
    }

    private func drawArrow(_ ctx: CGContext, from p1: CGPoint, to p2: CGPoint, color: CGColor, width: CGFloat) {
        let angle = atan2(p2.y - p1.y, p2.x - p1.x)
        let headLen = max(18.0, width * 4.2)
        let headAngle: CGFloat = .pi / 6.2

        let shaftEnd = CGPoint(
            x: p2.x - cos(angle) * (headLen * 0.65),
            y: p2.y - sin(angle) * (headLen * 0.65)
        )

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 10, color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.42])!)

        // Shaft
        ctx.setStrokeColor(color)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.move(to: p1)
        ctx.addLine(to: shaftEnd)
        ctx.strokePath()

        // Filled arrowhead
        let leftWing = CGPoint(x: p2.x - headLen * cos(angle - headAngle), y: p2.y - headLen * sin(angle - headAngle))
        let rightWing = CGPoint(x: p2.x - headLen * cos(angle + headAngle), y: p2.y - headLen * sin(angle + headAngle))

        ctx.beginPath()
        ctx.move(to: p2)
        ctx.addLine(to: leftWing)
        ctx.addLine(to: rightWing)
        ctx.closePath()
        ctx.setFillColor(color)
        ctx.fillPath()
        ctx.restoreGState()
    }

    private func drawCounterBadge(_ ctx: CGContext, center: CGPoint, radius: CGFloat, number: Int, fill: CGColor) {
        let circleRect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 10, color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.45])!)
        ctx.setFillColor(fill)
        ctx.fillEllipse(in: circleRect)
        ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.95])!)
        ctx.setLineWidth(max(2.0, radius * 0.14))
        ctx.strokeEllipse(in: circleRect)
        ctx.restoreGState()

        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, radius * 1.12, nil)
        let str = NSAttributedString(
            string: "\(number)",
            attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(colorSpace: colorSpace, components: [1, 1, 1, 1])!
            ]
        )
        let line = CTLineCreateWithAttributedString(str)
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        ctx.saveGState()
        ctx.textPosition = CGPoint(
            x: center.x - bounds.width * 0.5 - bounds.origin.x,
            y: center.y - bounds.height * 0.5 - bounds.origin.y
        )
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    private func drawTextCallout(_ ctx: CGContext, at pt: CGPoint, text: String, fill: CGColor, scale: Double) {
        let label = text.isEmpty ? "Annotation" : text
        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, CGFloat(18.0 * scale), nil)
        let str = NSAttributedString(
            string: label,
            attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(colorSpace: colorSpace, components: [1, 1, 1, 1])!
            ]
        )
        let line = CTLineCreateWithAttributedString(str)
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)

        let padX = CGFloat(14.0 * scale)
        let padY = CGFloat(9.0 * scale)
        let pillW = bounds.width + padX * 2
        let pillH = bounds.height + padY * 2
        let pillRect = CGRect(x: pt.x, y: pt.y - pillH * 0.5, width: pillW, height: pillH)
        let path = CGPath(roundedRect: pillRect, cornerWidth: pillH * 0.45, cornerHeight: pillH * 0.45, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 12, color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.42])!)
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.addPath(path)
        ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.30])!)
        ctx.setLineWidth(1.5)
        ctx.strokePath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.textPosition = CGPoint(
            x: pillRect.minX + padX - bounds.origin.x,
            y: pillRect.midY - bounds.height * 0.5 - bounds.origin.y
        )
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}

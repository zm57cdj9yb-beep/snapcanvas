import CoreGraphics
import CoreText
import Foundation

public enum DemoCanvasGenerator {
    /// Generates a crisp 1600×1020 Retina developer console screenshot with readable text (for live OCR)
    /// and a realistic CleanShot-style annotation starter set (arrow, step badges, highlight box, text callout, and redaction).
    public static func makeDemoCapture() -> (image: CGImage, document: SnapDocument) {
        let image = renderDeveloperDashboard(width: 1600, height: 1020)

        let annotations: [AnnotationItem] = [
            // 1. Real CIPixellate redaction directly over the PROD_API_TOKEN secret value (row index 2)
            AnnotationItem(
                tool: .pixelate,
                start: NormPoint(x: 0.432, y: 0.676),
                end: NormPoint(x: 0.775, y: 0.728),
                color: .dark,
                pixelateScale: 16.0
            ),
            // 2. Highlight rectangle around the production deploy status card
            AnnotationItem(
                tool: .rectangle,
                start: NormPoint(x: 0.230, y: 0.132),
                end: NormPoint(x: 0.590, y: 0.412),
                color: .sky,
                strokeWidth: 4.5
            ),
            // 3. Arrow pointing directly at the green "Deploy Release" button without overlapping KPI text
            AnnotationItem(
                tool: .arrow,
                start: NormPoint(x: 0.548, y: 0.348),
                end: NormPoint(x: 0.402, y: 0.288),
                color: .red,
                strokeWidth: 5.5
            ),
            // 4. Numbered step badges (CleanShot X signature feature)
            AnnotationItem(
                tool: .counter,
                start: NormPoint(x: 0.230, y: 0.132),
                end: NormPoint(x: 0.230, y: 0.132),
                color: .red,
                stepNumber: 1
            ),
            AnnotationItem(
                tool: .counter,
                start: NormPoint(x: 0.432, y: 0.676),
                end: NormPoint(x: 0.432, y: 0.676),
                color: .orange,
                stepNumber: 2
            ),
            // 5. Crisp callout pill right beside the redacted PROD_API_TOKEN
            AnnotationItem(
                tool: .text,
                start: NormPoint(x: 0.788, y: 0.702),
                end: NormPoint(x: 0.788, y: 0.702),
                color: .orange,
                text: "API Key Redacted"
            )
        ]

        let doc = SnapDocument(
            title: "API Console — Release Screenshot",
            style: BackdropStyle(
                presetID: "ocean-indigo",
                padding: 72,
                cornerRadius: 18,
                shadowIntensity: 0.72,
                aspect: .auto
            ),
            annotations: annotations
        )
        return (image, doc)
    }

    /// Generates overlapping vertical viewport slices of a tall document for real ScrollingStitcher testing & benchmarks.
    public static func makeOverlappingScrollFrames(
        width: Int = 1440,
        frameHeight: Int = 900,
        frameCount: Int = 4,
        overlapPixels: Int = 220
    ) -> (frames: [CGImage], expectedHeight: Int) {
        let step = frameHeight - overlapPixels
        let totalHeight = frameHeight + (frameCount - 1) * step
        let tall = renderLongFeedDocument(width: width, height: totalHeight)

        var frames: [CGImage] = []
        for i in 0..<frameCount {
            let yTop = i * step
            let crop = CGRect(x: 0, y: yTop, width: width, height: frameHeight)
            if let slice = tall.cropping(to: crop) {
                frames.append(slice)
            }
        }
        return (frames, totalHeight)
    }

    private static func renderDeveloperDashboard(width: Int, height: Int) -> CGImage {
        let cs = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        )!

        func col(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
            CGColor(colorSpace: cs, components: [r, g, b, a])!
        }

        // Base window surface
        ctx.setFillColor(col(0.082, 0.092, 0.122))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

        // Top window chrome
        ctx.setFillColor(col(0.115, 0.128, 0.165))
        ctx.fill(CGRect(x: 0, y: height - 60, width: width, height: 60))
        ctx.setFillColor(col(1, 1, 1, 0.08))
        ctx.fill(CGRect(x: 0, y: height - 61, width: width, height: 1))

        // macOS traffic lights
        for (x, c) in [(28.0, col(1, 0.37, 0.34)), (54.0, col(1, 0.74, 0.18)), (80.0, col(0.15, 0.80, 0.38))] {
            ctx.setFillColor(c)
            ctx.fillEllipse(in: CGRect(x: x, y: CGFloat(height - 37), width: 14, height: 14))
        }
        drawText(ctx, "EdgeDeploy Console — Production Cluster (eu-central-1)", x: 122, y: CGFloat(height - 38), size: 18, bold: true, color: col(0.92, 0.94, 0.98))

        // Sidebar
        ctx.setFillColor(col(0.095, 0.106, 0.14))
        ctx.fill(CGRect(x: 0, y: 0, width: 320, height: height - 61))
        ctx.setFillColor(col(1, 1, 1, 0.06))
        ctx.fill(CGRect(x: 320, y: 0, width: 1, height: height - 61))

        let nav = ["Deployments", "API Keys & Secrets", "Latency Metrics", "Edge Functions", "Audit Trail", "Settings"]
        for (i, label) in nav.enumerated() {
            let y = CGFloat(height - 132 - i * 54)
            if i == 0 {
                let pill = CGRect(x: 18, y: y - 10, width: 284, height: 42)
                ctx.addPath(CGPath(roundedRect: pill, cornerWidth: 10, cornerHeight: 10, transform: nil))
                ctx.setFillColor(col(0.22, 0.48, 0.98, 0.25))
                ctx.fillPath()
            }
            drawText(ctx, label, x: 38, y: y, size: 17, bold: i == 0, color: i == 0 ? col(0.62, 0.82, 1.0) : col(0.68, 0.73, 0.82))
        }

        // Card 1: Production Deploy Card
        let card1 = CGRect(x: 368, y: CGFloat(height - 420), width: 576, height: 286)
        drawCard(ctx, rect: card1, fill: col(0.125, 0.14, 0.185), stroke: col(1, 1, 1, 0.10))
        drawText(ctx, "Release v2.4.0 Ready", x: card1.minX + 28, y: card1.maxY - 52, size: 24, bold: true, color: col(0.96, 0.98, 1.0))
        drawText(ctx, "All 42 integration tests passed · 0 warnings", x: card1.minX + 28, y: card1.maxY - 86, size: 16, bold: false, color: col(0.64, 0.70, 0.82))

        // Green deploy button
        let btn = CGRect(x: card1.minX + 28, y: card1.maxY - 178, width: 230, height: 50)
        ctx.addPath(CGPath(roundedRect: btn, cornerWidth: 12, cornerHeight: 12, transform: nil))
        ctx.setFillColor(col(0.14, 0.76, 0.45))
        ctx.fillPath()
        drawText(ctx, "Deploy Release", x: btn.minX + 44, y: btn.minY + 16, size: 18, bold: true, color: col(1, 1, 1))
        drawText(ctx, "Region: Frankfurt · Canary 10% -> 100%", x: card1.minX + 28, y: card1.minY + 36, size: 15, bold: false, color: col(0.55, 0.62, 0.74))

        // Card 2: Latency KPI Card
        let card2 = CGRect(x: 980, y: CGFloat(height - 420), width: 576, height: 286)
        drawCard(ctx, rect: card2, fill: col(0.125, 0.14, 0.185), stroke: col(1, 1, 1, 0.10))
        drawText(ctx, "Global P95 Latency", x: card2.minX + 28, y: card2.maxY - 52, size: 22, bold: true, color: col(0.96, 0.98, 1.0))
        drawText(ctx, "18.4 ms", x: card2.minX + 28, y: card2.maxY - 122, size: 46, bold: true, color: col(0.32, 0.85, 0.62))
        drawText(ctx, "-42% compared to previous week", x: card2.minX + 28, y: card2.maxY - 160, size: 16, bold: false, color: col(0.64, 0.70, 0.82))

        // Mini sparkline bars
        let bars: [CGFloat] = [68, 62, 54, 48, 42, 34, 28, 24]
        for (i, bh) in bars.enumerated() {
            let br = CGRect(x: card2.minX + 28 + CGFloat(i) * 64, y: card2.minY + 26, width: 42, height: bh)
            ctx.addPath(CGPath(roundedRect: br, cornerWidth: 8, cornerHeight: 8, transform: nil))
            ctx.setFillColor(i >= 6 ? col(0.24, 0.84, 0.56) : col(0.28, 0.54, 0.98))
            ctx.fillPath()
        }

        // Card 3: Environment & Secrets Table (contains fake API key for Redaction demonstration!)
        let card3 = CGRect(x: 368, y: 48, width: 1188, height: 508)
        drawCard(ctx, rect: card3, fill: col(0.105, 0.118, 0.158), stroke: col(1, 1, 1, 0.10))
        drawText(ctx, "Environment Variables & Signing Credentials", x: card3.minX + 28, y: card3.maxY - 52, size: 22, bold: true, color: col(0.96, 0.98, 1.0))

        let rows: [(String, String, CGColor)] = [
            ("CLUSTER_REGION", "eu-central-1 (Frankfurt)", col(0.84, 0.88, 0.96)),
            ("BUILD_TARGET", "arm64-apple-macos14.0 (Swift 6)", col(0.84, 0.88, 0.96)),
            ("PROD_API_TOKEN", "sk_live_demo_84a9f2c71e90b3d4a1882c09", col(1.0, 0.74, 0.36)),
            ("TLS_CERT_STATUS", "Valid until 2027-09-14 (Auto-Renew)", col(0.32, 0.86, 0.56)),
            ("WEBHOOK_ENDPOINT", "https://api.edgedeploy.internal/hooks/v2", col(0.56, 0.78, 1.0)),
            ("HEALTH_CHECK", "HTTP 200 OK · 99.99% uptime (30d)", col(0.32, 0.86, 0.56))
        ]

        for (i, row) in rows.enumerated() {
            let ry = card3.maxY - 118 - CGFloat(i) * 64
            let rowBox = CGRect(x: card3.minX + 24, y: ry - 14, width: card3.width - 48, height: 48)
            ctx.addPath(CGPath(roundedRect: rowBox, cornerWidth: 10, cornerHeight: 10, transform: nil))
            ctx.setFillColor(i % 2 == 0 ? col(1, 1, 1, 0.035) : col(1, 1, 1, 0.015))
            ctx.fillPath()

            drawText(ctx, row.0, x: rowBox.minX + 18, y: ry + 2, size: 16, bold: true, color: col(0.66, 0.72, 0.84))
            drawText(ctx, row.1, x: rowBox.minX + 315, y: ry + 2, size: 17, bold: false, color: row.2)
        }

        return ctx.makeImage()!
    }

    private static func renderLongFeedDocument(width: Int, height: Int) -> CGImage {
        let cs = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        )!

        func col(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
            CGColor(colorSpace: cs, components: [r, g, b, a])!
        }

        ctx.setFillColor(col(0.08, 0.09, 0.12))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

        // Render distinct colored/numbered rows every 140 px so overlap detection has unambiguous visual features
        let cardH = 120
        let gap = 24
        let count = height / (cardH + gap)
        for i in 0..<count {
            let yTop = 28 + i * (cardH + gap)
            let cgY = CGFloat(height - yTop - cardH)
            let rect = CGRect(x: 48, y: cgY, width: CGFloat(width - 96), height: CGFloat(cardH))
            let hue = CGFloat((i * 37) % 360) / 360.0
            let accent = col(0.25 + 0.55 * abs(sin(hue * 6.28)), 0.35 + 0.45 * abs(cos(hue * 4.1)), 0.78)
            drawCard(ctx, rect: rect, fill: col(0.12, 0.14, 0.19), stroke: accent)

            // Distinct width bar per row
            let barW = CGFloat(180 + ((i * 193) % 720))
            let barRect = CGRect(x: rect.minX + 24, y: rect.minY + 22, width: barW, height: 18)
            ctx.addPath(CGPath(roundedRect: barRect, cornerWidth: 9, cornerHeight: 9, transform: nil))
            ctx.setFillColor(accent)
            ctx.fillPath()

            drawText(
                ctx,
                "Scrollable Feed Entry #\(i + 1) — Commit \(String(format: "%06x", (i + 1) * 48271))",
                x: rect.minX + 24,
                y: rect.maxY - 46,
                size: 21,
                bold: true,
                color: col(0.95, 0.97, 1.0)
            )
        }

        return ctx.makeImage()!
    }

    private static func drawCard(_ ctx: CGContext, rect: CGRect, fill: CGColor, stroke: CGColor) {
        let p = CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 16, transform: nil)
        ctx.addPath(p)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.addPath(p)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(1.5)
        ctx.strokePath()
    }

    private static func drawText(_ ctx: CGContext, _ text: String, x: CGFloat, y: CGFloat, size: CGFloat, bold: Bool, color: CGColor) {
        let font = CTFontCreateWithName((bold ? "Helvetica-Bold" : "Helvetica") as CFString, size, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
        ]
        let str = NSAttributedString(string: text, attributes: attrs)
        let line = CTLineCreateWithAttributedString(str)
        ctx.saveGState()
        ctx.textPosition = CGPoint(x: x, y: y)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}

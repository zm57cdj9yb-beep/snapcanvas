import Foundation
import SnapCanvasCore

@main
struct SnapCanvasBench {
    static func main() {
        do {
            let (demoImg, demoDoc) = DemoCanvasGenerator.makeDemoCapture()
            let renderer = CanvasRenderer()

            // 1. Studio render + 6 annotations + CIPixellate redaction (10 runs)
            let renderRuns = 10
            let tRender0 = CFAbsoluteTimeGetCurrent()
            var lastRendered = renderer.render(sourceImage: demoImg, style: demoDoc.style, annotations: demoDoc.annotations)
            for _ in 1..<renderRuns {
                lastRendered = renderer.render(sourceImage: demoImg, style: demoDoc.style, annotations: demoDoc.annotations)
            }
            let renderAvgMs = ((CFAbsoluteTimeGetCurrent() - tRender0) * 1000.0) / Double(renderRuns)

            // 2. PNG encoding
            guard let finalImg = lastRendered else {
                fputs("RENDER_FAILED\n", stderr)
                exit(1)
            }
            let tPng0 = CFAbsoluteTimeGetCurrent()
            let pngData = renderer.encodePNG(finalImg)
            let pngMs = (CFAbsoluteTimeGetCurrent() - tPng0) * 1000.0

            // 3. Scrolling Capture Stitcher (4 overlapping 1440x900 frames, 220px overlap)
            let (scrollFrames, expectedH) = DemoCanvasGenerator.makeOverlappingScrollFrames(
                width: 1440, frameHeight: 900, frameCount: 4, overlapPixels: 220
            )
            let stitcher = ScrollingStitcher()
            let tStitch0 = CFAbsoluteTimeGetCurrent()
            let stitched = try stitcher.stitch(scrollFrames)
            let stitchMs = (CFAbsoluteTimeGetCurrent() - tStitch0) * 1000.0

            // 4. Apple Vision On-Device OCR (.accurate) on 1600x1020 Retina capture
            let ocr = try VisionOCRService.recognizeText(in: demoImg)

            print("RENDER_AVG_MS=\(String(format: "%.1f", renderAvgMs)) OUT_W=\(finalImg.width) OUT_H=\(finalImg.height)")
            print("PNG_ENCODE_MS=\(String(format: "%.1f", pngMs)) BYTES=\(pngData?.count ?? 0)")
            print("STITCH_4X_MS=\(String(format: "%.1f", stitchMs)) OVERLAPS=\(stitched.overlaps) OUT_H=\(stitched.totalHeight) EXPECTED_H=\(expectedH)")
            print("VISION_OCR_MS=\(String(format: "%.1f", ocr.elapsedMs)) LINES=\(ocr.lineCount) CONF=\(String(format: "%.2f", ocr.averageConfidence))")
        } catch {
            fputs("BENCH_ERROR: \(error)\n", stderr)
            exit(1)
        }
    }
}

import CoreGraphics
import Foundation
import XCTest
@testable import SnapCanvasCore

final class SnapCanvasCoreTests: XCTestCase {

    func testCanvasRendererAppliesPaddingAspectAndAnnotations() {
        let (img, doc) = DemoCanvasGenerator.makeDemoCapture()
        let renderer = CanvasRenderer()

        let outAuto = renderer.render(sourceImage: img, style: doc.style, annotations: doc.annotations)
        XCTAssertNotNil(outAuto)
        XCTAssertEqual(outAuto?.width, img.width + Int(doc.style.padding * 2))
        XCTAssertEqual(outAuto?.height, img.height + Int(doc.style.padding * 2))

        var squareStyle = doc.style
        squareStyle.aspect = .square1x1
        let outSquare = renderer.render(sourceImage: img, style: squareStyle, annotations: doc.annotations)
        XCTAssertNotNil(outSquare)
        XCTAssertEqual(outSquare?.width, outSquare?.height)

        var transparentStyle = doc.style
        transparentStyle.presetID = "none"
        let outNone = renderer.render(sourceImage: img, style: transparentStyle, annotations: [])
        XCTAssertEqual(outNone?.width, img.width)
        XCTAssertEqual(outNone?.height, img.height)

        let png = renderer.encodePNG(outAuto!)
        XCTAssertNotNil(png)
        XCTAssertGreaterThan(png?.count ?? 0, 40_000)
    }

    func testPixelateRedactionAltersTargetPixels() {
        let (img, _) = DemoCanvasGenerator.makeDemoCapture()
        let renderer = CanvasRenderer()
        let noBackdrop = BackdropStyle(presetID: "none", padding: 0, cornerRadius: 0, shadowIntensity: 0)

        let clean = renderer.render(sourceImage: img, style: noBackdrop, annotations: [])!
        let redact = AnnotationItem(
            tool: .pixelate,
            start: NormPoint(x: 0.43, y: 0.56),
            end: NormPoint(x: 0.78, y: 0.62),
            pixelateScale: 18
        )
        let redacted = renderer.render(sourceImage: img, style: noBackdrop, annotations: [redact])!

        let cleanPNG = renderer.encodePNG(clean)!
        let redactedPNG = renderer.encodePNG(redacted)!
        XCTAssertNotEqual(cleanPNG, redactedPNG, "Redacted output must differ from unredacted source")
    }

    func testScrollingStitcherDetectsExactOverlapAndStitchesSeamlessly() throws {
        let (frames, expectedH) = DemoCanvasGenerator.makeOverlappingScrollFrames(
            width: 1200,
            frameHeight: 700,
            frameCount: 3,
            overlapPixels: 180
        )
        XCTAssertEqual(frames.count, 3)

        let stitcher = ScrollingStitcher()
        let result = try stitcher.stitch(frames)

        XCTAssertEqual(result.overlaps.count, 2)
        for ov in result.overlaps {
            XCTAssertEqual(ov, 180, accuracy: 2, "Detected overlap should match true 180px overlap")
        }
        XCTAssertEqual(result.totalHeight, expectedH, accuracy: 4)
        XCTAssertEqual(result.image.width, 1200)
        XCTAssertEqual(result.image.height, result.totalHeight)
    }

    func testVisionOCRRecognizesRealTextFromDemoCapture() throws {
        let (img, _) = DemoCanvasGenerator.makeDemoCapture()
        let ocr = try VisionOCRService.recognizeText(in: img)

        XCTAssertGreaterThanOrEqual(ocr.lineCount, 10)
        XCTAssertTrue(
            ocr.fullText.contains("Deploy Release") || ocr.fullText.contains("EdgeDeploy"),
            "Expected Vision OCR to read dashboard headings, got: \(ocr.fullText.prefix(200))"
        )
        XCTAssertTrue(
            ocr.fullText.contains("18.4 ms") || ocr.fullText.contains("PROD_API_TOKEN"),
            "Expected Vision OCR to read KPI/table text"
        )
    }

    func testSnapDocumentCodableRoundTrip() throws {
        let (_, doc) = DemoCanvasGenerator.makeDemoCapture()
        let data = try JSONEncoder().encode(doc)
        let decoded = try JSONDecoder().decode(SnapDocument.self, from: data)
        XCTAssertEqual(decoded, doc)
    }
}

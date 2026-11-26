import CoreGraphics
import Foundation
import Vision

public struct OCRResult: Equatable, Sendable {
    public let fullText: String
    public let lineCount: Int
    public let averageConfidence: Float
    public let elapsedMs: Double

    public init(fullText: String, lineCount: Int, averageConfidence: Float, elapsedMs: Double) {
        self.fullText = fullText
        self.lineCount = lineCount
        self.averageConfidence = averageConfidence
        self.elapsedMs = elapsedMs
    }
}

public enum VisionOCRService {
    /// Runs Apple's on-device Vision text recognition locally without network access.
    /// Defaults to `.fast` for instant screenshot text extraction; pass `accurate: true` for dense small prints.
    public static func recognizeText(in image: CGImage, accurate: Bool = false) throws -> OCRResult {
        let t0 = CFAbsoluteTimeGetCurrent()
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = accurate ? .accurate : .fast
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])

        let observations = request.results ?? []
        var lines: [String] = []
        var confSum: Float = 0

        for obs in observations {
            if let best = obs.topCandidates(1).first {
                lines.append(best.string)
                confSum += best.confidence
            }
        }

        let avgConf = lines.isEmpty ? 0 : confSum / Float(lines.count)
        let elapsedMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
        return OCRResult(
            fullText: lines.joined(separator: "\n"),
            lineCount: lines.count,
            averageConfidence: avgConf,
            elapsedMs: elapsedMs
        )
    }
}

import CoreGraphics
import Foundation

public struct StitchResult: Sendable {
    public let image: CGImage
    public let overlaps: [Int]
    public let totalHeight: Int
}

public enum StitchError: Error, LocalizedError, Sendable {
    case emptyInput
    case renderFailed

    public var errorDescription: String? {
        switch self {
        case .emptyInput: return "At least one frame is required for scrolling capture stitching."
        case .renderFailed: return "Failed to allocate stitched output image."
        }
    }
}

/// Vertical scrolling screenshot stitcher using subsampled luminance row-band SAD correlation.
public struct ScrollingStitcher: Sendable {
    public init() {}

    /// Stitches a sequence of top-to-bottom overlapping screenshots into one seamless vertical image.
    public func stitch(_ frames: [CGImage], maxOverlapRatio: Double = 0.75) throws -> StitchResult {
        guard let first = frames.first else { throw StitchError.emptyInput }
        if frames.count == 1 {
            return StitchResult(image: first, overlaps: [], totalHeight: first.height)
        }

        let width = first.width
        var overlaps: [Int] = []
        overlaps.reserveCapacity(frames.count - 1)

        var prevLuma = extractSubsampledLuma(first)
        for i in 1..<frames.count {
            let nextLuma = extractSubsampledLuma(frames[i])
            let overlap = findVerticalOverlap(
                top: prevLuma,
                bottom: nextLuma,
                maxOverlapRatio: maxOverlapRatio
            )
            overlaps.append(overlap)
            prevLuma = nextLuma
        }

        var totalHeight = first.height
        for i in 1..<frames.count {
            let addH = max(0, frames[i].height - overlaps[i - 1])
            totalHeight += addH
        }

        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: totalHeight,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            throw StitchError.renderFailed
        }

        // Draw from top of stitched canvas down (CoreGraphics origin is bottom-left)
        var cursorTopY = 0
        for (idx, frame) in frames.enumerated() {
            let skipTop = idx == 0 ? 0 : overlaps[idx - 1]
            let drawH = frame.height - skipTop
            guard drawH > 0 else { continue }

            let srcCrop = CGRect(x: 0, y: skipTop, width: frame.width, height: drawH)
            let piece = frame.cropping(to: srcCrop) ?? frame
            let cgY = totalHeight - cursorTopY - drawH
            ctx.draw(piece, in: CGRect(x: 0, y: cgY, width: width, height: drawH))
            cursorTopY += drawH
        }

        guard let out = ctx.makeImage() else { throw StitchError.renderFailed }
        return StitchResult(image: out, overlaps: overlaps, totalHeight: totalHeight)
    }

    private struct LumaGrid {
        let cols: Int
        let rows: Int
        let pixels: [UInt8]
    }

    private func extractSubsampledLuma(_ image: CGImage, cols: Int = 96) -> LumaGrid {
        let rows = image.height
        let actualCols = min(cols, max(1, image.width))
        var buf = [UInt8](repeating: 0, count: actualCols * rows)
        let cs = CGColorSpaceCreateDeviceGray()
        if let ctx = CGContext(
            data: &buf,
            width: actualCols,
            height: rows,
            bitsPerComponent: 8,
            bytesPerRow: actualCols,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) {
            ctx.interpolationQuality = .low
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: actualCols, height: rows))
        }
        return LumaGrid(cols: actualCols, rows: rows, pixels: buf)
    }

    /// Finds the overlap `k` (in pixels) where the bottom `k` rows of `top` match the top `k` rows of `bottom`.
    private func findVerticalOverlap(top: LumaGrid, bottom: LumaGrid, maxOverlapRatio: Double) -> Int {
        let cols = min(top.cols, bottom.cols)
        guard cols > 0, top.rows > 24, bottom.rows > 24 else { return 0 }

        let minOverlap = 16
        let maxOverlap = min(
            Int(Double(min(top.rows, bottom.rows)) * maxOverlapRatio),
            min(top.rows, bottom.rows) - 8
        )
        guard maxOverlap > minOverlap else { return 0 }

        // Coarse search (step 4 px) using a 24-row probe band near the seam for speed, then fine ±4 px search
        let probeHeight = 28
        var bestOverlap = 0
        var bestScore = Double.greatestFiniteMagnitude

        func seamCost(overlap: Int) -> Double {
            let rowsToCheck = min(probeHeight, overlap)
            let topStartRow = top.rows - overlap
            var sum = 0
            // Sample evenly across the overlap band
            let strideRow = max(1, overlap / rowsToCheck)
            var checked = 0
            var r = 0
            while r < overlap && checked < rowsToCheck {
                let topOff = (topStartRow + r) * top.cols
                let botOff = r * bottom.cols
                for c in 0..<cols {
                    let diff = Int(top.pixels[topOff + c]) - Int(bottom.pixels[botOff + c])
                    sum += abs(diff)
                }
                checked += 1
                r += strideRow
            }
            return Double(sum) / Double(max(1, checked * cols))
        }

        // Coarse sweep
        var cand = minOverlap
        while cand <= maxOverlap {
            let score = seamCost(overlap: cand)
            if score < bestScore {
                bestScore = score
                bestOverlap = cand
            }
            cand += 4
        }

        // Fine sweep around best coarse overlap
        let fineLo = max(minOverlap, bestOverlap - 5)
        let fineHi = min(maxOverlap, bestOverlap + 5)
        for overlap in fineLo...fineHi {
            let score = seamCost(overlap: overlap)
            if score < bestScore {
                bestScore = score
                bestOverlap = overlap
            }
        }

        // Reject poor matches (e.g., two completely unrelated images)
        return bestScore < 14.0 ? bestOverlap : 0
    }
}

import AppKit
import CoreGraphics
import Foundation
import ImageIO
import Observation
import SnapCanvasCore
import UniformTypeIdentifiers

@MainActor
@Observable
public final class EditorStore {
    public var document: SnapDocument = SnapDocument()
    public var sourceImage: CGImage?
    public var renderedImage: NSImage?
    public var currentLayout: CanvasLayout?

    public var activeTool: AnnotationTool = .arrow
    public var activeColor: RGBAColor = .red
    public var strokeWidth: Double = 4.5
    public var calloutText: String = "Check this"
    public var draftAnnotation: AnnotationItem?

    public var undoStack: [[AnnotationItem]] = []
    public var redoStack: [[AnnotationItem]] = []

    public var ocrResult: OCRResult?
    public var isRunningOCR: Bool = false
    public var statusMessage: String?
    public var lastSavedURL: URL?

    private let renderer = CanvasRenderer()
    private let stitcher = ScrollingStitcher()

    public init() {}

    public var nextStepNumber: Int {
        let maxStep = document.annotations
            .filter { $0.tool == .counter }
            .map(\.stepNumber)
            .max() ?? 0
        return maxStep + 1
    }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    public func bootstrapOnLaunch() {
        guard sourceImage == nil else { return }
        loadDemoCapture()
    }

    public func loadDemoCapture() {
        let (img, doc) = DemoCanvasGenerator.makeDemoCapture()
        self.sourceImage = img
        self.document = doc
        self.undoStack = []
        self.redoStack = []
        self.ocrResult = nil
        self.statusMessage = "Demo capture ready — draw annotations, test OCR, or capture your screen"
        rerender()
    }

    public func rerender() {
        guard let src = sourceImage else {
            renderedImage = nil
            currentLayout = nil
            return
        }
        let layout = renderer.computeLayout(sourceWidth: src.width, sourceHeight: src.height, style: document.style)
        self.currentLayout = layout
        if let cg = renderer.render(
            sourceImage: src,
            style: document.style,
            annotations: document.annotations,
            draftAnnotation: draftAnnotation
        ) {
            self.renderedImage = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        }
    }

    // MARK: - Drawing & Annotations

    public func beginDrawing(at point: NormPoint) {
        if activeTool == .counter {
            pushUndo()
            let item = AnnotationItem(
                tool: .counter,
                start: point,
                end: point,
                color: activeColor,
                strokeWidth: strokeWidth,
                stepNumber: nextStepNumber
            )
            document.annotations.append(item)
            statusMessage = "Placed Step #\(item.stepNumber)"
            rerender()
            return
        }

        if activeTool == .text {
            pushUndo()
            let item = AnnotationItem(
                tool: .text,
                start: point,
                end: point,
                color: activeColor,
                strokeWidth: strokeWidth,
                text: calloutText
            )
            document.annotations.append(item)
            statusMessage = "Placed text callout"
            rerender()
            return
        }

        draftAnnotation = AnnotationItem(
            tool: activeTool,
            start: point,
            end: point,
            color: activeColor,
            strokeWidth: strokeWidth,
            text: calloutText,
            stepNumber: nextStepNumber,
            pixelateScale: 16.0
        )
        rerender()
    }

    public func updateDrawing(to point: NormPoint) {
        guard var draft = draftAnnotation else { return }
        draft.end = point
        draftAnnotation = draft
        rerender()
    }

    public func finishDrawing() {
        guard let draft = draftAnnotation else { return }
        draftAnnotation = nil

        let dx = abs(draft.end.x - draft.start.x)
        let dy = abs(draft.end.y - draft.start.y)
        guard hypot(dx, dy) > 0.012 else {
            rerender()
            return
        }

        pushUndo()
        document.annotations.append(draft)
        statusMessage = "Added \(draft.tool.rawValue) (\(document.annotations.count) total)"
        rerender()
    }

    public func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(document.annotations)
        document.annotations = previous
        statusMessage = "Undid last annotation"
        rerender()
    }

    public func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(document.annotations)
        document.annotations = next
        statusMessage = "Redid annotation"
        rerender()
    }

    public func clearAnnotations() {
        guard !document.annotations.isEmpty else { return }
        pushUndo()
        document.annotations = []
        statusMessage = "Cleared all annotations"
        rerender()
    }

    public func updateStyle(_ mutate: (inout BackdropStyle) -> Void) {
        mutate(&document.style)
        rerender()
    }

    private func pushUndo() {
        undoStack.append(document.annotations)
        if undoStack.count > 40 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    // MARK: - Screen Capture (Native macOS screencapture)

    public func captureArea() {
        runSystemCapture(arguments: ["-i", "-x"], label: "Area Capture")
    }

    public func captureWindow() {
        runSystemCapture(arguments: ["-iW", "-x"], label: "Window Capture")
    }

    public func captureFullscreen() {
        runSystemCapture(arguments: ["-x"], label: "Full Screen")
    }

    private func runSystemCapture(arguments: [String], label: String) {
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("snapcanvas-\(UUID().uuidString).png")
        statusMessage = "Capturing \(label)..."

        Task.detached(priority: .userInitiated) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            proc.arguments = arguments + [tmpURL.path]
            do {
                try proc.run()
                proc.waitUntilExit()
            } catch {
                await MainActor.run {
                    self.statusMessage = "Capture failed: \(error.localizedDescription)"
                }
                return
            }

            guard FileManager.default.fileExists(atPath: tmpURL.path),
                  let src = CGImageSourceCreateWithURL(tmpURL as CFURL, nil),
                  let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
                await MainActor.run {
                    self.statusMessage = "Capture cancelled"
                }
                return
            }
            try? FileManager.default.removeItem(at: tmpURL)

            await MainActor.run {
                self.loadNewSourceImage(cg, title: label)
            }
        }
    }

    // MARK: - Scrolling Capture Stitcher & File / Clipboard Input

    public func stitchMultipleImages() {
        let panel = NSOpenPanel()
        panel.title = "Select 2+ Overlapping Screenshots to Stitch Vertically"
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .image]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }

        let urls = panel.urls.sorted { $0.lastPathComponent < $1.lastPathComponent }
        var frames: [CGImage] = []
        for u in urls {
            if let src = CGImageSourceCreateWithURL(u as CFURL, nil),
               let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) {
                frames.append(cg)
            }
        }
        guard frames.count >= 2 else {
            statusMessage = "Select at least 2 screenshots to stitch."
            return
        }
        do {
            let res = try stitcher.stitch(frames)
            loadNewSourceImage(res.image, title: "Stitched Scrolling Capture")
            statusMessage = "Stitched \(frames.count) frames -> \(res.image.width)×\(res.totalHeight) (overlaps: \(res.overlaps))"
        } catch {
            statusMessage = "Stitch failed: \(error.localizedDescription)"
        }
    }

    public func runDemoScrollStitch() {
        let (frames, _) = DemoCanvasGenerator.makeOverlappingScrollFrames(
            width: 1440, frameHeight: 720, frameCount: 3, overlapPixels: 180
        )
        do {
            let res = try stitcher.stitch(frames)
            loadNewSourceImage(res.image, title: "Scrolling Capture (3 Frames Stitched)")
            statusMessage = "Stitched 3 overlapping frames -> \(res.image.width)×\(res.totalHeight) px (overlaps: \(res.overlaps.map(String.init).joined(separator: ", ")) px)"
        } catch {
            statusMessage = "Scroll stitch error: \(error.localizedDescription)"
        }
    }

    public func openImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .heic, .image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url,
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return }
        loadNewSourceImage(cg, title: url.deletingPathExtension().lastPathComponent)
    }

    public func pasteFromClipboard() {
        let pb = NSPasteboard.general
        if let nsImg = NSImage(pasteboard: pb),
           let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            loadNewSourceImage(cg, title: "Clipboard Capture")
        } else {
            statusMessage = "No image found in clipboard"
        }
    }

    private func loadNewSourceImage(_ cg: CGImage, title: String) {
        sourceImage = cg
        document.title = title
        document.annotations = []
        undoStack = []
        redoStack = []
        ocrResult = nil
        statusMessage = "Loaded \(title) (\(cg.width)×\(cg.height))"
        rerender()
    }

    // MARK: - On-Device Vision OCR

    public func runOCR() {
        guard let img = sourceImage, !isRunningOCR else { return }
        isRunningOCR = true
        statusMessage = "Running on-device Apple Vision OCR..."

        Task.detached(priority: .userInitiated) {
            do {
                let result = try VisionOCRService.recognizeText(in: img)
                await MainActor.run {
                    self.ocrResult = result
                    self.isRunningOCR = false
                    self.statusMessage = String(format: "OCR extracted %d lines in %.0f ms", result.lineCount, result.elapsedMs)
                }
            } catch {
                await MainActor.run {
                    self.isRunningOCR = false
                    self.statusMessage = "OCR error: \(error.localizedDescription)"
                }
            }
        }
    }

    public func copyOCRText() {
        guard let text = ocrResult?.fullText, !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        statusMessage = "Copied \(ocrResult?.lineCount ?? 0) OCR lines to clipboard"
    }

    // MARK: - Copy & Export

    public func copyToClipboard() {
        guard let src = sourceImage,
              let finalCG = renderer.render(sourceImage: src, style: document.style, annotations: document.annotations),
              let pngData = renderer.encodePNG(finalCG) else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setData(pngData, forType: .png)
        statusMessage = String(format: "Copied %d×%d PNG (%.0f KB) to clipboard", finalCG.width, finalCG.height, Double(pngData.count) / 1024.0)
    }

    public func saveExport(asJPEG: Bool = false) {
        guard let src = sourceImage,
              let finalCG = renderer.render(sourceImage: src, style: document.style, annotations: document.annotations) else { return }

        let panel = NSSavePanel()
        panel.title = asJPEG ? "Save Annotated JPEG" : "Save Annotated PNG"
        panel.allowedContentTypes = asJPEG ? [.jpeg] : [.png]
        let clean = document.title.replacingOccurrences(of: " ", with: "_")
        panel.nameFieldStringValue = asJPEG ? "\(clean).jpg" : "\(clean).png"
        guard panel.runModal() == .OK, let dest = panel.url else { return }

        let data = asJPEG ? renderer.encodeJPEG(finalCG) : renderer.encodePNG(finalCG)
        guard let payload = data else {
            statusMessage = "Failed to encode image"
            return
        }
        do {
            try payload.write(to: dest)
            lastSavedURL = dest
            statusMessage = String(format: "Saved %@ (%.0f KB)", dest.lastPathComponent, Double(payload.count) / 1024.0)
        } catch {
            statusMessage = "Save error: \(error.localizedDescription)"
        }
    }

    public func revealLastSaved() {
        guard let url = lastSavedURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

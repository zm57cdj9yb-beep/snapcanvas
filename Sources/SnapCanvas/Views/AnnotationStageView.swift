import SnapCanvasCore
import SwiftUI

struct AnnotationStageView: View {
    @Bindable var store: EditorStore

    var body: some View {
        VStack(spacing: 12) {
            // Floating CleanShot-style Annotation Tool Bar
            HStack(spacing: 10) {
                HStack(spacing: 4) {
                    ForEach(AnnotationTool.allCases) { tool in
                        let selected = store.activeTool == tool
                        Button {
                            store.activeTool = tool
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: tool.sfSymbol)
                                    .font(.system(size: 12, weight: .semibold))
                                Text(tool.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .fixedSize()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(selected ? Color.indigo : Color.clear)
                            )
                            .foregroundStyle(selected ? .white : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                Divider().frame(height: 20).opacity(0.25)

                // Color Swatches
                HStack(spacing: 6) {
                    ForEach(RGBAColor.palette, id: \.name) { entry in
                        let isSelected = store.activeColor == entry.color
                        Button {
                            store.activeColor = entry.color
                        } label: {
                            Circle()
                                .fill(Color(red: entry.color.r, green: entry.color.g, blue: entry.color.b))
                                .frame(width: 17, height: 17)
                                .overlay(
                                    Circle()
                                        .stroke(isSelected ? Color.white : Color.white.opacity(0.20), lineWidth: isSelected ? 2.2 : 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .help(entry.name)
                    }
                }

                Spacer()

                // Undo / Redo / Clear
                HStack(spacing: 6) {
                    Button {
                        store.undo()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!store.canUndo)
                    .keyboardShortcut("z", modifiers: .command)
                    .help("Undo (⌘Z)")

                    Button {
                        store.redo()
                    } label: {
                        Image(systemName: "arrow.uturn.forward")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!store.canRedo)
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                    .help("Redo (⇧⌘Z)")

                    Button {
                        store.clearAnnotations()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(store.document.annotations.isEmpty)
                    .help("Clear Annotations")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: NSColor(calibratedRed: 0.085, green: 0.09, blue: 0.115, alpha: 1.0)))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08), lineWidth: 1))
            )

            // Main Interactive Canvas Stage
            GeometryReader { geo in
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(nsColor: NSColor(calibratedRed: 0.06, green: 0.065, blue: 0.085, alpha: 1.0)))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        )

                    if let nsImg = store.renderedImage, let layout = store.currentLayout {
                        let fitted = fittedImageRect(
                            imageSize: CGSize(width: layout.canvasWidth, height: layout.canvasHeight),
                            containerSize: CGSize(width: max(40, geo.size.width - 32), height: max(40, geo.size.height - 32))
                        )

                        Image(nsImage: nsImg)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: fitted.width, height: fitted.height)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .shadow(color: .black.opacity(0.45), radius: 20, y: 10)
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        let norm = mapViewPointToSourceNorm(
                                            point: value.location,
                                            viewSize: fitted.size,
                                            imageNormRect: layout.imageNormalizedRect
                                        )
                                        if store.draftAnnotation == nil {
                                            store.beginDrawing(at: norm)
                                        } else {
                                            store.updateDrawing(to: norm)
                                        }
                                    }
                                    .onEnded { _ in
                                        store.finishDrawing()
                                    }
                            )
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "camera.viewfinder")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("Capture your screen or paste an image (⌘V)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    // Top-right dimensions HUD
                    if let layout = store.currentLayout {
                        VStack {
                            HStack {
                                Spacer()
                                Text("\(String(layout.canvasWidth))×\(String(layout.canvasHeight)) · \(store.document.annotations.count) annotations")
                                    .font(.caption.monospacedDigit().weight(.medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(.ultraThinMaterial, in: Capsule())
                                    .foregroundStyle(.white.opacity(0.9))
                            }
                            Spacer()
                        }
                        .padding(16)
                        .allowsHitTesting(false)
                    }
                }
            }

            // Bottom Status Bar
            HStack(spacing: 12) {
                Label(store.document.title, systemImage: "photo")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer()

                if let status = store.statusMessage {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                if store.lastSavedURL != nil {
                    Button("Reveal File") {
                        store.revealLastSaved()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func fittedImageRect(imageSize: CGSize, containerSize: CGSize) -> CGRect {
        let imgAspect = imageSize.width / max(1, imageSize.height)
        let boxAspect = containerSize.width / max(1, containerSize.height)
        let w: CGFloat
        let h: CGFloat
        if imgAspect > boxAspect {
            w = containerSize.width
            h = w / imgAspect
        } else {
            h = containerSize.height
            w = h * imgAspect
        }
        return CGRect(x: 0, y: 0, width: max(1, w), height: max(1, h))
    }

    private func mapViewPointToSourceNorm(point: CGPoint, viewSize: CGSize, imageNormRect: CGRect) -> NormPoint {
        let canvasX = Double(point.x / max(1, viewSize.width))
        let canvasY = Double(point.y / max(1, viewSize.height))
        let localX = (canvasX - imageNormRect.origin.x) / max(0.001, imageNormRect.width)
        let localY = (canvasY - imageNormRect.origin.y) / max(0.001, imageNormRect.height)
        return NormPoint(x: localX, y: localY)
    }
}

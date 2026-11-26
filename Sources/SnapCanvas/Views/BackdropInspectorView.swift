import SnapCanvasCore
import SwiftUI

struct BackdropInspectorView: View {
    @Bindable var store: EditorStore

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                // 1. Backdrop Presets
                sectionHeader("Backdrop", icon: "paintpalette")
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(BackdropPreset.allPresets) { preset in
                        let active = store.document.style.presetID == preset.id
                        Button {
                            store.updateStyle { $0.presetID = preset.id }
                        } label: {
                            Group {
                                if preset.isTransparent {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(Color.white.opacity(0.06))
                                        Image(systemName: "nosign")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                    }
                                } else {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    Color(red: preset.topLeading.r, green: preset.topLeading.g, blue: preset.topLeading.b),
                                                    Color(red: preset.bottomTrailing.r, green: preset.bottomTrailing.g, blue: preset.bottomTrailing.b)
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                }
                            }
                            .frame(height: 34)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(active ? Color.white : Color.white.opacity(0.14), lineWidth: active ? 2.2 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .help(preset.name)
                    }
                }

                Divider().opacity(0.25)

                // 2. Frame & Aspect
                sectionHeader("Frame & Ratio", icon: "aspectratio")
                HStack(spacing: 6) {
                    ForEach(CanvasAspect.allCases) { ratio in
                        let active = store.document.style.aspect == ratio
                        Button {
                            store.updateStyle { $0.aspect = ratio }
                        } label: {
                            Text(ratio.rawValue)
                                .font(.caption.weight(.semibold))
                                .fixedSize()
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(active ? Color.indigo : Color.white.opacity(0.06))
                                )
                                .foregroundStyle(active ? .white : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                sliderRow(
                    title: "Padding",
                    valueText: "\(Int(store.document.style.padding)) px",
                    value: Binding(
                        get: { store.document.style.padding },
                        set: { v in store.updateStyle { $0.padding = v } }
                    ),
                    range: 0...140
                )

                sliderRow(
                    title: "Corner Radius",
                    valueText: "\(Int(store.document.style.cornerRadius)) px",
                    value: Binding(
                        get: { store.document.style.cornerRadius },
                        set: { v in store.updateStyle { $0.cornerRadius = v } }
                    ),
                    range: 0...32
                )

                sliderRow(
                    title: "Shadow",
                    valueText: "\(Int(store.document.style.shadowIntensity * 100))%",
                    value: Binding(
                        get: { store.document.style.shadowIntensity },
                        set: { v in store.updateStyle { $0.shadowIntensity = v } }
                    ),
                    range: 0...1
                )

                Divider().opacity(0.25)

                // 3. Tool Options
                sectionHeader("Annotation Style", icon: "pencil.tip.crop.circle")
                sliderRow(
                    title: "Stroke Width",
                    valueText: String(format: "%.1f pt", store.strokeWidth),
                    value: $store.strokeWidth,
                    range: 2...12
                )

                if store.activeTool == .text {
                    TextField("Callout text...", text: $store.calloutText)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                }

                Divider().opacity(0.25)

                // 4. On-Device Apple Vision OCR
                sectionHeader("Text Recognition (OCR)", icon: "text.viewfinder")

                HStack(spacing: 8) {
                    Button {
                        store.runOCR()
                    } label: {
                        HStack(spacing: 6) {
                            if store.isRunningOCR {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "doc.text.viewfinder")
                            }
                            Text(store.isRunningOCR ? "Scanning..." : "Extract Text")
                                .fixedSize()
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.sourceImage == nil || store.isRunningOCR)

                    if store.ocrResult != nil {
                        Button {
                            store.copyOCRText()
                        } label: {
                            Label("Copy", systemImage: "doc.on.doc")
                                .fixedSize()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.indigo)
                    }
                }

                if let ocr = store.ocrResult {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("\(ocr.lineCount) lines · \(Int(ocr.averageConfidence * 100))% conf")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(Int(ocr.elapsedMs)) ms")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.green)
                        }
                        ScrollView {
                            Text(ocr.fullText)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.88))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .frame(height: 82)
                    }
                    .padding(8)
                    .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.08), lineWidth: 1))
                }

                Divider().opacity(0.25)

                // 5. Scrolling Capture & Export
                sectionHeader("Scrolling & Export", icon: "square.and.arrow.up")

                HStack(spacing: 8) {
                    Button {
                        store.stitchMultipleImages()
                    } label: {
                        Label("Stitch Files", systemImage: "rectangle.split.1x2")
                            .font(.caption.weight(.medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        store.runDemoScrollStitch()
                    } label: {
                        Label("Demo Scroll", systemImage: "scroll")
                            .font(.caption.weight(.medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                HStack(spacing: 8) {
                    Button {
                        store.copyToClipboard()
                    } label: {
                        Label("Copy PNG", systemImage: "doc.on.clipboard")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)
                    .keyboardShortcut("c", modifiers: .command)

                    Button {
                        store.saveExport(asJPEG: false)
                    } label: {
                        Label("Save PNG", systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .keyboardShortcut("s", modifiers: .command)
                }
            }
            .padding(16)
        }
        .frame(width: 296)
        .background(Color(nsColor: NSColor(calibratedRed: 0.085, green: 0.09, blue: 0.115, alpha: 1.0)))
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)
        }
    }

    private func sectionHeader(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
    }

    private func sliderRow(
        title: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(valueText)
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(.primary)
            }
            Slider(value: value, in: range)
                .controlSize(.small)
                .tint(.indigo)
        }
    }
}

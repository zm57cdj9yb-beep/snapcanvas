import AppKit
import SnapCanvasCore
import SwiftUI

@MainActor
final class MenuBarCompanion: NSObject {
    private var statusItem: NSStatusItem?
    private weak var store: EditorStore?

    func attach(to store: EditorStore) {
        self.store = store
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = item.button {
            btn.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "SnapCanvas")
            btn.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.addItem(withTitle: "Capture Area", action: #selector(onArea), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Capture Window", action: #selector(onWindow), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Capture Fullscreen", action: #selector(onFull), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Open SnapCanvas Window", action: #selector(onOpen), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Quit SnapCanvas", action: #selector(onQuit), keyEquivalent: "q").target = self
        item.menu = menu
        self.statusItem = item
    }

    @objc private func onArea() { store?.captureArea() }
    @objc private func onWindow() { store?.captureWindow() }
    @objc private func onFull() { store?.captureFullscreen() }
    @objc private func onOpen() { NSApp.activate(ignoringOtherApps: true) }
    @objc private func onQuit() { NSApp.terminate(nil) }
}

struct MainEditorView: View {
    @Bindable var store: EditorStore

    var body: some View {
        HStack(spacing: 0) {
            AnnotationStageView(store: store)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: NSColor(calibratedRed: 0.055, green: 0.06, blue: 0.078, alpha: 1.0)))

            BackdropInspectorView(store: store)
        }
        .preferredColorScheme(.dark)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button {
                    store.captureArea()
                } label: {
                    Label("Area", systemImage: "crop")
                }
                .help("Capture Selected Area")

                Button {
                    store.captureWindow()
                } label: {
                    Label("Window", systemImage: "macwindow")
                }
                .help("Capture Window")

                Button {
                    store.captureFullscreen()
                } label: {
                    Label("Screen", systemImage: "display")
                }
                .help("Capture Full Screen")

                Button {
                    store.pasteFromClipboard()
                } label: {
                    Label("Paste", systemImage: "doc.on.clipboard")
                }
                .keyboardShortcut("v", modifiers: .command)
                .help("Paste from Clipboard (⌘V)")

                Button {
                    store.openImage()
                } label: {
                    Label("Open", systemImage: "folder")
                }
                .help("Open Image File")
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    store.runOCR()
                } label: {
                    Label("OCR", systemImage: "text.viewfinder")
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                .help("Extract Text with Apple Vision OCR (⇧⌘O)")

                Button {
                    store.copyToClipboard()
                } label: {
                    Label("Copy PNG", systemImage: "doc.on.doc")
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
            }
        }
        .onAppear {
            store.bootstrapOnLaunch()
        }
    }
}

@main
struct SnapCanvasApp: App {
    @State private var store = EditorStore()
    @State private var menuBar = MenuBarCompanion()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup("SnapCanvas Studio") {
            MainEditorView(store: store)
                .frame(minWidth: 1120, minHeight: 740)
                .onAppear {
                    menuBar.attach(to: store)
                }
        }
        .defaultSize(width: 1380, height: 850)
        .windowToolbarStyle(.unified(showsTitle: true))
    }
}

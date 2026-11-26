# Changelog

## [1.0.0] - 2026-11-26

### Added
- Native Swift 6 / SwiftUI / AppKit screenshot editor (`SnapCanvas.app`, `2.1 MB`, zero external Swift packages) + `NSStatusItem` menu bar companion.
- Native macOS capture modes (Area, Window, Full Screen), clipboard paste (`⌘V`), and image file open.
- 7 interactive canvas tools: Arrow, Box, Highlighter, `CIPixellate` Redact, sequential Step Badges, Text Callout, and Spotlight with Undo/Redo (`⌘Z` / `⇧⌘Z`).
- Vertical `ScrollingStitcher` using subsampled luminance row-band SAD correlation (`26.4 ms` for 4× `1440×900` frames on Apple M2).
- On-device Apple `Vision` OCR (`218.8 ms` offline on `1600×1020` capture) with 1-click Copy.
- 8 studio backdrop presets, padding, corner radius, drop shadow, aspect presets, 1-click Copy PNG (`⌘C`), and Save PNG (`⌘S`).
- 5 end-to-end XCTests and reproducible Apple M2 benchmark suite.

# SnapCanvas

**Open-source CleanShot X alternative for macOS.** Native Swift 6 screenshot editor with interactive vector annotations, `CIPixellate` redaction, vertical scrolling capture stitching, studio backdrops, and on-device Apple Vision OCR — zero Electron, zero external Swift packages, 2.1 MB signed `.app`.

![SnapCanvas Studio on macOS](docs/assets/hero-app.png)

## Why SnapCanvas

[CleanShot X](https://cleanshot.com/) set the bar for macOS screenshot workflows — clean backgrounds, step badges, instant blur/redaction, scrolling capture, and built-in OCR — but requires a paid license and annual renewal for updates. SnapCanvas brings the core local screenshot studio to macOS as a lightweight, MIT-licensed Swift 6 app.

## Features

- **Native macOS Capture + Menu Bar Companion:** Capture Area (`screencapture -i`), Window (`-iW`), Full Screen (`-x`), Paste from Clipboard (`⌘V`), or open any local image directly from the toolbar or `NSStatusItem` menu bar icon.
- **7 Interactive Vector & Privacy Tools:** Draw **Arrows**, **Boxes**, **Highlighters**, **Pixelate Redactions** (`CIPixellate`), sequential **Step Badges (`1`, `2`, `3`…)**, **Text Callouts**, and **Spotlights** directly on the canvas with full Undo/Redo (`⌘Z` / `⇧⌘Z`).
- **Vertical Scrolling Capture Stitcher:** Computes exact vertical pixel overlap across overlapping screenshots using subsampled luminance band correlation (`ScrollingStitcher`) and stitches them seamlessly (`0 px` error on synthetic test feeds).
- **On-Device Apple Vision OCR (`⇧⌘O`):** Extracts text locally on Apple Silicon via `VNRecognizeTextRequest` in ~219 ms with 1-click Copy — zero cloud uploads.
- **Studio Backdrops & Instant Clipboard Export:** 8 backdrop presets (7 curated gradients + Transparent), padding (`0–140 px`), corner radius (`0–32 px`), soft drop shadow, aspect presets (`Auto`, `16:9`, `4:3`, `1:1`), 1-click `Copy PNG` (`⌘C`), and `Save PNG` (`⌘S`).
- **Safe First-Launch Demo:** Opens with a crisp 1600×1020 developer console screenshot and 6 example annotations (including real pixelate redaction over a sample API key) so you can test every tool and OCR immediately.

## Install

### Prebuilt Binary (Apple Silicon, macOS 14+)

1. Download `SnapCanvas-v1.0.0-macOS-arm64.zip` from [Releases](https://github.com/zm57cdj9yb-beep/snapcanvas/releases/latest).
2. Unzip and move `SnapCanvas.app` to `/Applications`.
3. Releases are currently ad-hoc signed (not Apple-notarized yet). Clear quarantine once on first launch:
   ```bash
   xattr -cr /Applications/SnapCanvas.app
   ```

### Build from Source

Requires macOS 14+ and Xcode 16+ (Swift 6):

```bash
git clone https://github.com/zm57cdj9yb-beep/snapcanvas.git
cd snapcanvas
swift test
./scripts/build_app.sh release
open build/SnapCanvas.app
```

## Benchmarks (Apple M2, 8 GB RAM)

Reproducible via [`./benchmarks/run_benchmarks.sh`](benchmarks/run_benchmarks.sh) (details in [`benchmarks/RESULTS.md`](benchmarks/RESULTS.md)):

| Workload | Result | Details |
|---|---|---|
| Studio render + 6 annotations + `CIPixellate` (`1744×1164`) | **`32.5 ms`** | 10-run average |
| Lossless PNG encode (`1744×1164`, `599 KB`) | **`27.6 ms`** | `ImageIO` |
| 4-frame Scrolling Capture Stitch (`1440×900` × 4 → `1440×2940`) | **`26.4 ms`** | Exact `[220, 220, 220]` px overlap |
| On-device Apple Vision OCR (`1600×1020`, 26 lines) | **`218.8 ms`** | 100% offline |
| Combined Peak RSS / Signed `.app` size | **`81.1 MB`** / **`2.1 MB`** | Zero external packages |

## Comparison

| Tool | License / Price | Vector Annotations & Redact | Studio Backdrops | On-Device OCR | Scrolling Stitch | Engine |
|---|---|---|---|---|---|---|
| **SnapCanvas** | **MIT (Free)** | Yes (7 tools + `CIPixellate`) | Yes (8 presets) | Yes (`Vision`) | Yes (multi-frame stitch) | Native Swift 6 (`2.1 MB`) |
| CleanShot X | Commercial (\$29 + renewals) | Yes | Yes | Yes | Yes (live scroll) | Native macOS |
| Shottr | Freemium (\$12+) | Yes | Limited | Yes | Yes | Native macOS |
| Flameshot | GPL-3.0 (Free) | Yes | No | No | No | Qt / C++ |

### When another tool is a better fit
- **CleanShot X** if you need live automated scroll-wheel capture, pinned floating screenshots, screen recording, or CleanShot Cloud hosting.
- **Shottr** if you want pixel rulers and color-picker loupes built into a global hotkey overlay.

## Current Limitations

- **Scrolling capture in `v1.0.0`:** Stitches 2+ overlapping captured/imported screenshots via `Stitch Files` (or `Demo Scroll`); live automated scroll-wheel capture is planned next.
- **Ad-hoc signing:** Downloaded zips require `xattr -cr /Applications/SnapCanvas.app` once on first launch.
- **No cloud upload:** SnapCanvas is strictly offline by design — exports go straight to your clipboard or local filesystem.

## License

MIT — see [LICENSE](LICENSE).

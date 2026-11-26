# SnapCanvas — Reproducible Benchmarks

Measured on **Apple M2 (8 GB RAM, macOS 27.2)** with the release build (`swift build -c release`).

## How to Reproduce

```bash
./benchmarks/run_benchmarks.sh
```

## Results (`v1.0.0`)

| Benchmark | Workload | Time | Notes |
|---|---|---:|---|
| **Studio Compositing + Annotations** | `1600×1020` source + 6 annotations + real `CIPixellate` redaction + backdrop & shadow (`1744×1164` out, 10-run avg) | **`32.5 ms`** | ~30.8 fps interactive |
| **Lossless PNG Encode** | `1744×1164` RGBA studio output (`599 KB`) | **`27.6 ms`** | `ImageIO` PNG |
| **Scrolling Capture Stitcher** | 4 overlapping `1440×900` frames (`220 px` true overlap) → `1440×2940` | **`26.4 ms`** | Detected `[220, 220, 220]` px (`0 px` error) |
| **Apple Vision On-Device OCR** | `VNRecognizeTextRequest` (`.fast`) on `1600×1020` text-dense capture | **`218.8 ms`** | 26 lines extracted offline |

- **Peak RSS (entire combined run including Vision OCR & 4-frame stitching):** **`81.1 MB`** (`85,000,192` bytes)
- **Signed App Bundle (`build/SnapCanvas.app`):** **`2.1 MB`** (zero external Swift packages)

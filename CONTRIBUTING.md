# Contributing to SnapCanvas

Contributions are welcome! SnapCanvas is pure Swift 6 with zero external Swift packages.

## Local Development

```bash
swift test
./scripts/build_app.sh debug
open build/SnapCanvas.app
```

## Guidelines
- Keep `SnapCanvasCore` free of UI imports where possible (AppKit is only used in `ScreenRecorder`).
- Add XCTests in `Tests/SnapCanvasCoreTests/` for engine, compositor, or export changes.
- Run `swift test` and `./benchmarks/run_benchmarks.sh` before opening a PR.

# ui — UI client (per-platform)

User-facing entry: pick a wallpaper, play/pause, settings. Talks to the Rust core (via `CoreBridge`), not to the render layer.

## macOS (`ui/macos/`)

- `main.swift` — nib-less bootstrap.
- `AppDelegate.swift` — `NSStatusItem` menu (Choose MP4 / Play / Pause / Quit).
- `Info.plist` — `LSUIElement=true` (menu-bar agent, no Dock icon).
- `wallace-Bridging-Header.h` — imports `wallace_core.h`.
- `project.yml` — xcodegen spec.
- `build-rust.sh` — builds + stages the Rust staticlib (runs as xcodegen preBuild).

## Build & run

```bash
cd ui/macos && xcodegen generate && open wallace.xcodeproj   # Cmd+R
```

## Status / next

M1: menu-bar app, pick a local MP4. UI is the most easily-swappable layer — a Tauri UI can replace this later with no changes to core/render. Catalog browsing UI lands with M3.

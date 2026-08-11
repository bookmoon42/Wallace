# client — concrete frontend client

The product: form + interaction only. Calls intent ops via the `api` layer (`CoreBridge`); owns the composition root (creates + wires api ↔ platform). Never touches the C ABI or decode/render directly.

## macOS (`client/macos/`)

- `main.swift` — nib-less bootstrap.
- `AppDelegate.swift` — `NSStatusItem` menu (Choose MP4 / Play / Pause / Quit); creates `CoreBridge` + `WallpaperRenderer` and wires state → render.
- `Info.plist` — `LSUIElement=true` (menu-bar agent, no Dock icon).
- `wallace-Bridging-Header.h` — imports `wallace_core.h` (exposes the C ABI to Swift target-wide).
- `project.yml` — xcodegen spec.
- `build-rust.sh` — builds + stages the Rust staticlib (runs as xcodegen preBuild).

## Build & run

```bash
cd client/macos && xcodegen generate && open wallace.xcodeproj   # Cmd+R
```

## Status / next

M1: menu-bar app, pick a local MP4. The client is the most easily-swappable layer — a Tauri UI or a full settings window can replace it with no changes to core/api/platform. Catalog browsing UI lands with M3.

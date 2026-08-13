# client — concrete frontend client

The product: form + interaction only. Calls intent ops via the `api` layer (`CoreBridge`); owns the composition root (creates + wires api ↔ platform). Never touches the C ABI or decode/render directly.

## macOS — native menu-bar (`client/macos/`)

- `main.swift` — nib-less bootstrap.
- `AppDelegate.swift` — `NSStatusItem` menu (Choose MP4 / Play / Pause / Displays / Quit); creates `CoreBridge` + `WallpaperRenderer` and wires state → render.
- `Info.plist` — `LSUIElement=true` (menu-bar agent, no Dock icon).
- `wallace-Bridging-Header.h` — imports `wallace_core.h` (exposes the C ABI to Swift target-wide).
- `project.yml` — xcodegen spec.
- `build-rust.sh` — builds + stages the Rust staticlib (runs as xcodegen preBuild).

```bash
cd client/macos && xcodegen generate && open wallace.xcodeproj   # Cmd+R
```

## macOS — Tauri desktop client (`client/macos/tauri/`)

Tauri v2 + vanilla HTML/CSS/JS frontend. Neumorphic (极简/自适应/拟态) design system: soft extruded/inset elements, dual shadows, light + dark adaptive. Main interface shell only — functionality fills in with C2+.

- `src/index.html` — main window layout (sidebar + preview + top/bottom bars).
- `src/style.css` — neumorphic design tokens + layout + adaptive breakpoints.
- `src/main.js` — minimal interactivity (placeholder buttons).
- `src-tauri/` — Rust backend (minimal `tauri::Builder`, no core integration yet).

```bash
cd client/macos/tauri && npm install && npm run dev   # opens the window
```

## Status / next

M1: menu-bar app, pick a local MP4.
M2: multi-monitor + visibility-pause + per-display selection.
C1: Tauri client shell (this dir) — visual only, no core integration yet. C2 wires the catalog browsing UI. Catalog browsing lands with M3 (done) + C2 (next).

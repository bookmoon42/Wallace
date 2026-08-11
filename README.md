# wallace

Cross-platform live wallpaper product. Layered & decoupled: one Rust core, per-platform native render shells behind a minimal C ABI. **macOS first.**

> **Status: M1 (single-screen spine) done & verified.** Next: M2 — multi-monitor + visibility-pause (in `platform/macos`).

## Layout

- `core/` — Rust shared core (C ABI). Holds "what should be playing" + play/pause intent.
- `api/` — interface layer. Per-platform FFI binding of the C ABI — the stable operation surface (source / play / pause / state) between client and core. `api/macos/` = Swift `CoreBridge`.
- `client/` — concrete frontend client: product form + interaction only. `client/macos/` = Swift menu-bar app (app target, xcodegen project, build script).
- `platform/` — per-platform native decode+render layer. `platform/macos/` = AVFoundation.

The seam at `api/` lets client UX and core features evolve in parallel — sync point is the operation set, not implementation. A different client (Tauri, settings window) can replace `client/` with no changes to core/api/platform.

## Data flow

```
AppDelegate ──setSource(path)──► CoreBridge (api/macos) ──FFI──► Rust wallace_core_set_source
Rust mutates state, fires callback ──► CoreBridge.stateChanged (main thread)
   ──► WallpaperRenderer.apply(state) ──► WallpaperWindow.play(url)
```

The FFI contract is `core/wallace_core.h` — intent-level only (source / play / pause / get_state / callback). Frames never cross the boundary; decode + display stay native. The why/gotchas live in code comments where relevant.

## Build & run (macOS)

```bash
brew install xcodegen
cd /Users/leolew/pros/wallace/client/macos && xcodegen generate && open wallace.xcodeproj
# Xcode: Cmd+R → menu-bar "rectangle.stack" icon → Choose MP4… → pick sample.mp4
```

Rust core builds automatically via the `build-rust.sh` preBuild script. Test asset: `/Users/leolew/pros/wallace/sample.mp4` (gitignored).

## Roadmap

- **M2 (next)** — `platform/macos`: multi-monitor (one window per `NSScreen` + rebuild on `didChangeScreenParameters`) + visibility-pause (pause when desktop not visible).
- **M3** — `core/`: wallpaper catalog (local index + CDN metadata), LRU cache. New catalog ops land in `api/`.
- **M4** — distribution: `.dmg` + Developer ID + notarization + Sparkle auto-update.
- **M5** — second platform (Windows: WorkerW + MediaFoundation).

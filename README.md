# wallace

Cross-platform live wallpaper product. Layered & decoupled: one Rust core, per-platform native render shells behind a minimal C ABI. **macOS first.**

> **Status: M1 (single-screen spine) done & verified. M2 (multi-monitor + visibility-pause) implemented, pending verification.**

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

Two parallel tracks — functional spine (core/platform) and client (product/interaction). The `api/` seam lets them move independently; either track can advance without blocking the other, syncing only at the operation interface.

### Functional spine

- **M2 (implemented, pending verification)** — `platform/macos`: multi-monitor (one window per `NSScreen` + rebuild on `didChangeScreenParameters`) + visibility-pause (pause when desktop not visible).
- **M3** — `core/`: wallpaper catalog (local index + CDN metadata), LRU cache. New catalog ops land in `api/`.
- **M4** — distribution: `.dmg` + Developer ID + notarization + Sparkle auto-update.
- **M5** — second platform (Windows: WorkerW + MediaFoundation).

### Client & interaction

Form factor: **menu-bar agent (`LSUIElement`, no Dock icon) + on-demand settings window.** The menu bar stays the always-available entry point (pick wallpaper, play/pause, status); a separate window opens for browsing and configuration. A wallpaper app's resting state is background — no persistent main window.

- **C1** — menu-bar client design: first-run onboarding (how to pick a wallpaper), state feedback (playing/paused visible in menu + status icon), menu structure beyond the M1 minimal set.
- **C2** — independent settings window (pairs with M3): wallpaper grid/preview, set-as-wallpaper flow. Window opened from the menu, closed when done; `LSUIElement` retained so no Dock icon.
- **C3** — settings & preferences: playback fit/fill modes, rotation/scheduling, launch-at-login. Persisted client-side; surfaced in the settings window.
- **C4** — distribution-ready client UX (pairs with M4): onboarding flow, about window, Sparkle auto-update surface.

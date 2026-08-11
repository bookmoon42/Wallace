# platform — per-platform native render layer

Each subdirectory is one platform's decode+render shell, implementing the contract in `core/wallace_core.h`. Subscribes to core state; owns windows, video playback, multi-monitor, visibility pause.

## macOS (`platform/macos/`)

- `WallpaperWindow.swift` — borderless `NSWindow` at the desktop level, hosts an `AVPlayerLayer`.
- `WallpaperRenderer.swift` — `apply(state)`: ensures window, (re)loads on source change, resume/pause otherwise.

> `CoreBridge.swift` (the Swift FFI binding / state dispatch) lives in `api/macos/` — the interface layer, not here.

## Status

M1: single window on `NSScreen.main`, plain `AVPlayer` + manual seek-to-zero loop. Desktop-level window placement validated (video renders behind icons, icons clickable, follows Spaces).

## Next: M2 extends here

- **Multi-monitor**: one window per `NSScreen` + rebuild on `NSApplication.didChangeScreenParametersNotification`.
- **Visibility-pause**: subscribe to `NSWorkspace` notifications (full-screen app frontmost / active Space changed / display sleep / battery) → pause `player.rate` locally (don't write back to core — core holds intent, render holds actual).

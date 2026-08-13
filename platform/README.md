# platform — per-platform native render layer

Each subdirectory is one platform's decode+render shell, implementing the contract in `core/wallace_core.h`. Subscribes to core state; owns windows, video playback, multi-monitor, visibility pause.

## macOS (`platform/macos/`)

- `WallpaperWindow.swift` — borderless `NSWindow` at the desktop level, hosts an `AVPlayerLayer`.
- `WallpaperRenderer.swift` — `apply(state)`: ensures one window per `NSScreen`, (re)loads on source change, resume/pause per intent + visibility. Rebuilds all windows on screen-parameter change.
- `VisibilityMonitor.swift` — tracks whether the desktop is visible (system/display sleep, screensaver/lock, full-screen app frontmost). Per-screen occlusion via `CGWindowListCopyWindowInfo`.

> `CoreBridge.swift` (the Swift FFI binding / state dispatch) lives in `api/macos/` — the interface layer, not here.

## Status

M1: single window on `NSScreen.main`, plain `AVPlayer` + manual seek-to-zero loop. Desktop-level window placement validated (video renders behind icons, icons clickable, follows Spaces).

M2 (done & verified): multi-monitor (one `WallpaperWindow` per `NSScreen`, keyed by displayID, rebuilt on `didChangeScreenParametersNotification`) + visibility-pause (`VisibilityMonitor` pauses `AVPlayer.rate` locally when the desktop is hidden — globally for sleep/screensaver, per-screen for full-screen apps via `CGDisplayBounds` intersection — without writing back to core) + per-display selection (Displays submenu, `activeDisplayIDs` set) + video fill (`resizeAspectFill`).

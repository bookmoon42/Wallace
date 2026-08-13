# api — interface layer

The stable product operation surface between client and core. Per-platform FFI binding of the C ABI in `core/wallace_core.h`.

This is the seam that lets client UX and core features evolve in parallel — the sync point is the operation set (source / play / pause / state / catalog), not implementation. A different client (Tauri, settings window) calls the same operations; core doesn't know or care which client is driving.

## macOS (`api/macos/`)

- `CoreBridge.swift` — wraps the C ABI; owns the core handle; registers the FFI state + catalog callbacks; dispatches state snapshots to the main thread and copies strings immediately (they point into core-owned memory).

## Status

- **M1**: state ops — `setSource` / `play` / `pause` / `onState`.
- **M3**: catalog ops — `catalogCount` / `catalogEntry(at:)` / `refreshCatalog` / `onCatalogChanged`. `WallaceCatalogEntry` struct (id, title, sourcePath, sourceUrl, isDownloaded).
- **Next**: CDN catalog ops (browse remote, download, cache eviction) land here when C2 exercises them.

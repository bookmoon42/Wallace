# api — interface layer

The stable product operation surface between client and core. Per-platform FFI binding of the C ABI in `core/wallace_core.h`.

This is the seam that lets client UX and core features evolve in parallel — the sync point is the operation set (source / play / pause / state), not implementation. A different client (Tauri, settings window) calls the same operations; core doesn't know or care which client is driving.

## macOS (`api/macos/`)

- `CoreBridge.swift` — wraps the C ABI; owns the core handle; registers the FFI state callback; dispatches state snapshots to the main thread and copies `source_path` immediately (it points into core-owned memory).

## Status / next

M1: the operation set is the 3 intent calls + 1 state read + 1 callback from `wallace_core.h`. M3 extends here when the catalog lands — new catalog/browse/cache ops get added to the C ABI and bound here, then the client calls them.

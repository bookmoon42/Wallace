# core — Rust shared core

Holds current wallpaper source + play/pause **intent** + wallpaper catalog. Exposes a minimal C ABI consumed by every platform's render layer.

## Files

- `Cargo.toml` — `crate-type = ["staticlib"]`, lib name `wallace_core` → `libwallace_core.a`.
- `src/lib.rs` — the `extern "C"` surface. State behind `RwLock`, callbacks behind `Mutex`.
- `wallace_core.h` — the shared interface contract (10 functions + 2 callbacks + 3 structs).

## Build

`cargo build --release` → `target/release/libwallace_core.a`. Staged into `client/macos/vendor/` by `build-rust.sh`.

## Status

**M1**: core holds source + play/pause state **in memory only**.

**M3**: wallpaper catalog added — local index (scans `~/Library/Application Support/Wallace/Wallpapers/` for `.mp4` files) + catalog state behind `RwLock` + catalog callback. C ABI: `catalog_count`, `catalog_get`, `catalog_refresh`, `catalog_set_callback`. Swift wrappers in `api/macos/CoreBridge.swift`.

CDN metadata fetch and LRU cache eviction are interface-ready but not yet exercised (no HTTP dependency — add when a real platform exercises it, per the header's rule). The render layer stays unaware — it still just receives a `source_path` via the contract.

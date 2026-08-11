# core — Rust shared core

Holds current wallpaper source + play/pause **intent**. Exposes a minimal C ABI consumed by every platform's render layer.

## Files

- `Cargo.toml` — `crate-type = ["staticlib"]`, lib name `wallace_core` → `libwallace_core.a`.
- `src/lib.rs` — the `extern "C"` surface. State behind `RwLock`, the FFI callback behind `Mutex`.
- `wallace_core.h` — the shared interface contract (6 functions + 1 callback + 2 structs).

## Build

`cargo build --release` → `target/release/libwallace_core.a`. Staged into `client/macos/vendor/` by `build-rust.sh`.

## Status

M1: core holds source + play/pause state **in memory only**. M3 extends here with the wallpaper catalog: local index + remote (CDN) metadata + on-demand download + LRU cache. The render layer stays unaware — it still just receives a `source_path` via the contract.

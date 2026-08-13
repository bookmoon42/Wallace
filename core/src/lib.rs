//! Wallace shared core — the "what should be playing" brain.
//!
//! Intent-level only: it knows the current source + play/pause intent.
//! It does NOT touch frames, screens, or display — those stay native.
//! See `wallace_core.h` for the FFI contract.
//!
//! M3: wallpaper catalog — local index (scan a directory for .mp4 files) +
//! catalog state behind RwLock + catalog callback. CDN metadata fetch and
//! LRU cache eviction are interface-ready but not yet exercised (no HTTP
//! dependency — add when a real platform exercises it, per the header's rule).

use std::ffi::{CStr, CString};
use std::os::raw::{c_char, c_int, c_void};
use std::path::PathBuf;
use std::sync::{Mutex, RwLock};

// ---- State (play/pause intent) ----

/// FFI out-struct. `#[repr(C)]` so its layout matches `wallace_state` in the header.
#[repr(C)]
pub struct WallaceStateOut {
    pub source_path: *const c_char,
    pub is_playing: c_int,
}

/// Internal state.
#[derive(Default)]
struct WallaceState {
    source: Option<CString>,
    is_playing: bool,
}

/// FFI callback invoked on every state change, on the calling thread.
pub type StateCallback = unsafe extern "C" fn(*mut c_void);

// ---- Catalog ----

/// FFI out-struct for a catalog entry. Strings point into core-owned memory;
/// callers MUST copy them immediately (same safety contract as wallace_state).
#[repr(C)]
pub struct WallaceCatalogEntryOut {
    pub id: *const c_char,
    pub title: *const c_char,
    pub source_path: *const c_char,  // NULL if not downloaded / no local path
    pub source_url: *const c_char,  // NULL if local wallpaper
    pub is_downloaded: c_int,
}

/// Internal catalog entry. Owns its strings.
struct CatalogEntry {
    id: String,
    title: String,
    source_path: Option<PathBuf>,
    source_url: Option<String>,
    is_downloaded: bool,
}

/// Internal catalog state.
struct Catalog {
    entries: Vec<CatalogEntry>,
    /// CStrings handed to the caller via `catalog_get`. Valid until the next
    /// `catalog_get` or `catalog_refresh` call (both clear this). The caller
    /// copies immediately per the header contract.
    ffi_strings: Vec<CString>,
    local_dir: PathBuf,
}

impl Default for Catalog {
    fn default() -> Self {
        let local_dir = dirs_local_wallpapers_dir();
        Catalog {
            entries: Vec::new(),
            ffi_strings: Vec::new(),
            local_dir,
        }
    }
}

impl Catalog {
    /// Scan `local_dir` for `.mp4` files and rebuild local entries. Each file
    /// becomes a catalog entry: id/title = filename stem, source_path = full path.
    /// Remote entries (from a future CDN fetch) are preserved.
    fn refresh_local(&mut self) {
        // Ensure the dir exists (create if missing — first-run friendly).
        let _ = std::fs::create_dir_all(&self.local_dir);

        let mut locals = Vec::new();
        if let Ok(read_dir) = std::fs::read_dir(&self.local_dir) {
            for entry in read_dir.flatten() {
                let path = entry.path();
                if path.extension().and_then(|e| e.to_str()) == Some("mp4") {
                    let stem = path
                        .file_stem()
                        .and_then(|s| s.to_str())
                        .unwrap_or("untitled")
                        .to_owned();
                    locals.push(CatalogEntry {
                        id: stem.clone(),
                        title: stem,
                        source_path: Some(path),
                        source_url: None,
                        is_downloaded: true,
                    });
                }
            }
        }
        // Keep remote entries (source_url Some) from a future CDN fetch; replace
        // only the local ones. For M3 (no CDN yet) this is just the local set.
        self.entries.retain(|e| e.source_url.is_some());
        self.entries.append(&mut locals);
        self.ffi_strings.clear();
    }

    /// Snapshot entry `index` into the FFI out-struct. Stores CStrings in
    /// `ffi_strings` so the pointers remain valid until the next call clears
    /// them. Returns false if out of bounds.
    fn snapshot(&mut self, index: usize, out: &mut WallaceCatalogEntryOut) -> bool {
        let Some(e) = self.entries.get(index) else {
            return false;
        };
        // Build CString versions and store them so the pointers outlive this call.
        self.ffi_strings.clear();
        let make = |s: &str| -> CString { CString::new(s).unwrap_or_default() };

        self.ffi_strings.push(make(&e.id));
        let id_ptr = self.ffi_strings[0].as_ptr();

        self.ffi_strings.push(make(&e.title));
        let title_ptr = self.ffi_strings[1].as_ptr();

        let (path_ptr, url_ptr);
        let mut next = 2;
        if let Some(p) = e.source_path.as_ref().and_then(|p| p.to_str()) {
            self.ffi_strings.push(make(p));
            path_ptr = self.ffi_strings[next].as_ptr();
            next += 1;
        } else {
            path_ptr = std::ptr::null();
        }
        if let Some(u) = e.source_url.as_ref() {
            self.ffi_strings.push(make(u));
            url_ptr = self.ffi_strings[next].as_ptr();
        } else {
            url_ptr = std::ptr::null();
        }

        *out = WallaceCatalogEntryOut {
            id: id_ptr,
            title: title_ptr,
            source_path: path_ptr,
            source_url: url_ptr,
            is_downloaded: if e.is_downloaded { 1 } else { 0 },
        };
        true
    }
}

/// `~/Library/Application Support/Wallace/Wallpapers/` on macOS. Falls back to
/// `./wallpapers` if the home dir can't be determined.
fn dirs_local_wallpapers_dir() -> PathBuf {
    if let Some(home) = std::env::var_os("HOME") {
        PathBuf::from(home)
            .join("Library")
            .join("Application Support")
            .join("Wallace")
            .join("Wallpapers")
    } else {
        PathBuf::from("wallpapers")
    }
}

// ---- Core handle ----

/// Opaque core handle exported to Swift.
pub struct WallaceCore {
    state: RwLock<WallaceState>,
    callback: Mutex<Option<(*mut c_void, StateCallback)>>,
    catalog: RwLock<Catalog>,
    catalog_callback: Mutex<Option<(*mut c_void, StateCallback)>>,
}

impl WallaceCore {
    /// Mutate state under the write lock, then fire the callback *outside*
    /// the state lock (avoids reentrancy if the callback reads state back).
    fn mutate<F: FnOnce(&mut WallaceState)>(&self, f: F) {
        let cb = {
            let mut s = self.state.write().unwrap();
            f(&mut s);
            *self.callback.lock().unwrap()
        };
        if let Some((ctx, cb)) = cb {
            // SAFETY: caller (Swift) registered this fn pointer + ctx together.
            unsafe { cb(ctx) };
        }
    }

    /// Fire the catalog callback (outside the catalog lock).
    fn fire_catalog_callback(&self) {
        let cb = *self.catalog_callback.lock().unwrap();
        if let Some((ctx, cb)) = cb {
            unsafe { cb(ctx) };
        }
    }
}

// ---- FFI surface (see wallace_core.h). Keep minimal & intent-level. ----

#[no_mangle]
pub extern "C" fn wallace_core_new() -> *mut WallaceCore {
    Box::into_raw(Box::new(WallaceCore {
        state: RwLock::new(WallaceState::default()),
        callback: Mutex::new(None),
        catalog: RwLock::new(Catalog::default()),
        catalog_callback: Mutex::new(None),
    }))
}

#[no_mangle]
pub extern "C" fn wallace_core_free(c: *mut WallaceCore) {
    if !c.is_null() {
        // SAFETY: `c` came from `wallace_core_new` (Box::into_raw); reclaim it.
        unsafe { drop(Box::from_raw(c)) };
    }
}

#[no_mangle]
pub extern "C" fn wallace_core_set_source(c: *mut WallaceCore, path: *const c_char) {
    if c.is_null() {
        return;
    }
    let core = unsafe { &*c };
    // Clone the C string so the core owns it independently of the caller's buffer.
    let source = if path.is_null() {
        None
    } else {
        Some(unsafe { CStr::from_ptr(path) }.to_owned())
    };
    core.mutate(|s| {
        s.source = source;
        s.is_playing = true; // setting a source implies intent to play
    });
}

#[no_mangle]
pub extern "C" fn wallace_core_play(c: *mut WallaceCore) {
    if c.is_null() {
        return;
    }
    unsafe { &*c }.mutate(|s| s.is_playing = true);
}

#[no_mangle]
pub extern "C" fn wallace_core_pause(c: *mut WallaceCore) {
    if c.is_null() {
        return;
    }
    unsafe { &*c }.mutate(|s| s.is_playing = false);
}

/// SAFETY: `source_path` points into core-owned memory (the CString stored in
/// state). Callers MUST copy it immediately. Safe in M1 because all access is
/// on the main thread (no concurrent `set_source` racing this read).
#[no_mangle]
pub extern "C" fn wallace_core_get_state(c: *const WallaceCore, out: *mut WallaceStateOut) {
    if c.is_null() || out.is_null() {
        return;
    }
    let core = unsafe { &*c };
    let s = core.state.read().unwrap();
    unsafe {
        (*out).source_path = match &s.source {
            Some(cs) => cs.as_ptr(),
            None => std::ptr::null(),
        };
        (*out).is_playing = if s.is_playing { 1 } else { 0 };
    }
}

#[no_mangle]
pub extern "C" fn wallace_core_set_state_callback(
    c: *mut WallaceCore,
    cb: StateCallback,
    ctx: *mut c_void,
) {
    if c.is_null() {
        return;
    }
    let core = unsafe { &*c };
    *core.callback.lock().unwrap() = Some((ctx, cb));
}

// ---- Catalog FFI ----

/// Number of entries in the catalog.
#[no_mangle]
pub extern "C" fn wallace_core_catalog_count(c: *const WallaceCore) -> usize {
    if c.is_null() {
        return 0;
    }
    let core = unsafe { &*c };
    core.catalog.read().unwrap().entries.len()
}

/// Read catalog entry at `index` into `out`. Returns false if out of bounds.
/// Strings point into core-owned memory (valid until the next catalog_get or
/// catalog_refresh call). Callers MUST copy immediately.
#[no_mangle]
pub extern "C" fn wallace_core_catalog_get(
    c: *const WallaceCore,
    index: usize,
    out: *mut WallaceCatalogEntryOut,
) -> bool {
    if c.is_null() || out.is_null() {
        return false;
    }
    let core = unsafe { &*c };
    // Write lock: snapshot() stores CStrings in ffi_strings for the caller.
    let mut cat = core.catalog.write().unwrap();
    // SAFETY: `out` was null-checked above.
    cat.snapshot(index, unsafe { &mut *out })
}

/// Rescan the local wallpapers directory and rebuild catalog entries. Fires
/// the catalog callback when done.
#[no_mangle]
pub extern "C" fn wallace_core_catalog_refresh(c: *mut WallaceCore) {
    if c.is_null() {
        return;
    }
    let core = unsafe { &*c };
    {
        let mut cat = core.catalog.write().unwrap();
        cat.refresh_local();
    }
    core.fire_catalog_callback();
}

/// Register a callback fired whenever the catalog changes (after refresh).
#[no_mangle]
pub extern "C" fn wallace_core_catalog_set_callback(
    c: *mut WallaceCore,
    cb: StateCallback,
    ctx: *mut c_void,
) {
    if c.is_null() {
        return;
    }
    let core = unsafe { &*c };
    *core.catalog_callback.lock().unwrap() = Some((ctx, cb));
}

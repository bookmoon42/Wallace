//! Wallace shared core — the "what should be playing" brain.
//!
//! Intent-level only: it knows the current source + play/pause intent.
//! It does NOT touch frames, screens, or display — those stay native.
//! See `wallace_core.h` for the FFI contract.

use std::ffi::{CStr, CString};
use std::os::raw::{c_char, c_int, c_void};
use std::sync::{Mutex, RwLock};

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

/// Opaque core handle exported to Swift.
pub struct WallaceCore {
    state: RwLock<WallaceState>,
    callback: Mutex<Option<(*mut c_void, StateCallback)>>,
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
}

// ---- FFI surface (see wallace_core.h). Keep minimal & intent-level. ----

#[no_mangle]
pub extern "C" fn wallace_core_new() -> *mut WallaceCore {
    Box::into_raw(Box::new(WallaceCore {
        state: RwLock::new(WallaceState::default()),
        callback: Mutex::new(None),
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

// CoreBridge.swift — Swift wrapper over the wallace_core C ABI.
//
// Owns the core handle and the FFI callback. Core fires the callback on the
// calling thread (main, since the UI drives); we dispatch to main to be safe,
// then hand a parsed WallaceState snapshot to whoever wired `onState`.

import Foundation

/// A snapshot of core state delivered to the render layer.
struct WallaceState {
    let sourcePath: String?   // nil = no wallpaper set
    let isPlaying: Bool       // user intent
}

final class CoreBridge {
    private var handle: OpaquePointer?    // wallace_core* (opaque to Swift)
    private var renderCallback: ((WallaceState) -> Void)?

    init() {
        handle = wallace_core_new()
        // Register the FFI callback. `self` is passed as ctx via Unmanaged; the
        // static trampoline re-enters the instance. Core keeps no Swift refs, so
        // unretained is correct for the bridge's lifetime.
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        wallace_core_set_state_callback(handle, { ctx in
            let me = Unmanaged<CoreBridge>.fromOpaque(ctx!).takeUnretainedValue()
            me.stateChanged()
        }, ctx)
    }

    deinit {
        wallace_core_free(handle)
    }

    /// Render layer registers here. Also pushes an initial state on attach.
    func onState(_ cb: @escaping (WallaceState) -> Void) {
        renderCallback = cb
        stateChanged()
    }

    // ---- intent (called by UI) ----
    func setSource(_ path: String?) {
        if let path = path {
            path.withCString { ptr in wallace_core_set_source(handle, ptr) }
        } else {
            wallace_core_set_source(handle, nil)  // nil = clear
        }
    }
    func play()  { wallace_core_play(handle) }
    func pause() { wallace_core_pause(handle) }

    // ---- state read (called from the FFI callback) ----
    private func stateChanged() {
        var out = wallace_state()
        wallace_core_get_state(handle, &out)
        // source_path points into core-owned memory; copy the string NOW
        // (see the SAFETY note in lib.rs — safe because we're on main thread).
        let path: String? = {
            if let p = out.source_path { return String(cString: p) } else { return nil }
        }()
        let state = WallaceState(sourcePath: path, isPlaying: out.is_playing != 0)
        if Thread.isMainThread {
            renderCallback?(state)
        } else {
            DispatchQueue.main.async { [weak self] in self?.renderCallback?(state) }
        }
    }
}

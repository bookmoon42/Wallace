// CoreBridge.swift — Swift wrapper over the wallace_core C ABI.
//
// Owns the core handle and the FFI callbacks. Core fires callbacks on the
// calling thread (main, since the UI drives); we dispatch to main to be safe,
// then hand parsed snapshots to whoever wired `onState` / `onCatalogChanged`.

import Foundation

/// A snapshot of core state delivered to the render layer.
struct WallaceState {
    let sourcePath: String?   // nil = no wallpaper set
    let isPlaying: Bool       // user intent
}

/// A catalog entry read from core. Strings are copied eagerly from core-owned
/// memory (safe — core's ffi_strings are only valid until the next catalog call).
struct WallaceCatalogEntry {
    let id: String
    let title: String
    let sourcePath: String?   // local/cached path, nil if not downloaded
    let sourceUrl: String?   // CDN URL, nil if local
    let isDownloaded: Bool
}

final class CoreBridge {
    private var handle: OpaquePointer?    // wallace_core* (opaque to Swift)
    private var renderCallback: ((WallaceState) -> Void)?
    private var catalogCallback: (() -> Void)?

    init() {
        handle = wallace_core_new()
        // Register the FFI callbacks. `self` is passed as ctx via Unmanaged; the
        // static trampolines re-enter the instance. Core keeps no Swift refs, so
        // unretained is correct for the bridge's lifetime.
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        wallace_core_set_state_callback(handle, { ctx in
            let me = Unmanaged<CoreBridge>.fromOpaque(ctx!).takeUnretainedValue()
            me.stateChanged()
        }, ctx)
        wallace_core_catalog_set_callback(handle, { ctx in
            let me = Unmanaged<CoreBridge>.fromOpaque(ctx!).takeUnretainedValue()
            me.catalogChanged()
        }, ctx)
    }

    deinit {
        wallace_core_free(handle)
    }

    // ---- State (play/pause intent) ----

    /// Render layer registers here. Also pushes an initial state on attach.
    func onState(_ cb: @escaping (WallaceState) -> Void) {
        renderCallback = cb
        stateChanged()
    }

    func setSource(_ path: String?) {
        if let path = path {
            path.withCString { ptr in wallace_core_set_source(handle, ptr) }
        } else {
            wallace_core_set_source(handle, nil)
        }
    }
    func play()  { wallace_core_play(handle) }
    func pause() { wallace_core_pause(handle) }

    // ---- Catalog (M3) ----

    /// Register a callback fired whenever the catalog changes (after refresh).
    func onCatalogChanged(_ cb: @escaping () -> Void) {
        catalogCallback = cb
    }

    /// Rescan the local wallpapers directory and rebuild entries. Core fires
    /// the catalog callback when done.
    func refreshCatalog() {
        wallace_core_catalog_refresh(handle)
    }

    /// Number of entries in the catalog.
    func catalogCount() -> Int {
        wallace_core_catalog_count(handle)
    }

    /// Read entry at `index`. Returns nil if out of bounds. Strings are copied
    /// immediately from core-owned memory (valid only until the next catalog call).
    func catalogEntry(at index: Int) -> WallaceCatalogEntry? {
        var entry = wallace_catalog_entry()
        guard wallace_core_catalog_get(handle, index, &entry) != 0 else { return nil }
        // Copy NOW — these pointers are invalid after the next catalog_get/refresh.
        let id = entry.id.map { String(cString: $0) } ?? ""
        let title = entry.title.map { String(cString: $0) } ?? ""
        let path = entry.source_path.map { String(cString: $0) }
        let url = entry.source_url.map { String(cString: $0) }
        return WallaceCatalogEntry(
            id: id, title: title,
            sourcePath: path, sourceUrl: url,
            isDownloaded: entry.is_downloaded != 0
        )
    }

    // ---- FFI callback handlers ----

    private func stateChanged() {
        var out = wallace_state()
        wallace_core_get_state(handle, &out)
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

    private func catalogChanged() {
        if Thread.isMainThread {
            catalogCallback?()
        } else {
            DispatchQueue.main.async { [weak self] in self?.catalogCallback?() }
        }
    }
}

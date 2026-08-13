// wallace_core.h — the shared interface between the Rust core and per-platform
// render layers.
//
// KEEP MINIMAL & INTENT-LEVEL: no frames, no screens, no decoding here.
// Rule: add a method ONLY when a real platform exercises it.

#ifndef WALLACE_CORE_H
#define WALLACE_CORE_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct wallace_core wallace_core;

// ---- State (play/pause intent) ----

// Snapshot of core state, read by the render layer inside its state callback.
// source_path points into core-owned memory: callers MUST copy it immediately.
typedef struct {
    const char *source_path;  // UTF-8 path, NULL if no wallpaper set
    int is_playing;           // 0 = paused, 1 = playing (user intent)
} wallace_state;

// Invoked on every state change, on the thread that made the change.
// Render layer implementations must dispatch to their UI/media thread as needed.
typedef void (*wallace_state_callback)(void *ctx);

// lifecycle
wallace_core *wallace_core_new(void);
void wallace_core_free(wallace_core *c);

// intent (called by UI)
void wallace_core_set_source(wallace_core *c, const char *path);  // NULL clears
void wallace_core_play(wallace_core *c);
void wallace_core_pause(wallace_core *c);

// state read (called by render layer, typically inside the callback)
void wallace_core_get_state(const wallace_core *c, wallace_state *out);

// subscription (render layer registers; core invokes on any state change)
void wallace_core_set_state_callback(wallace_core *c, wallace_state_callback cb, void *ctx);

// ---- Catalog (M3) ----

// Snapshot of a catalog entry. Strings point into core-owned memory and are
// valid until the next catalog_get or catalog_refresh call. Callers MUST copy
// immediately.
typedef struct {
    const char *id;           // unique ID (e.g. filename stem)
    const char *title;        // display name
    const char *source_path;  // local/cached path, NULL if not downloaded
    const char *source_url;   // CDN URL, NULL if local wallpaper
    int is_downloaded;        // 1 if cached locally, 0 if not
} wallace_catalog_entry;

// Returns the number of entries in the catalog.
size_t wallace_core_catalog_count(const wallace_core *c);

// Read catalog entry at `index` into `out`. Returns 0 if out of bounds.
// Strings are valid until the next catalog_get or catalog_refresh call.
int wallace_core_catalog_get(const wallace_core *c, size_t index, wallace_catalog_entry *out);

// Rescan the local wallpapers directory and rebuild entries. Fires the catalog
// callback when done.
void wallace_core_catalog_refresh(wallace_core *c);

// Register a callback fired whenever the catalog changes (after refresh).
void wallace_core_catalog_set_callback(wallace_core *c, wallace_state_callback cb, void *ctx);

#ifdef __cplusplus
}
#endif

#endif // WALLACE_CORE_H

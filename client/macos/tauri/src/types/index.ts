// Shared types for the Wallace Tauri client.
// These mirror the Rust core structs (wallace_state, wallace_catalog_entry)
// and the Swift WallaceState / WallaceCatalogEntry in api/macos.

/** Snapshot of core play/pause intent. */
export interface WallaceState {
  sourcePath: string | null;
  isPlaying: boolean;
}

/** A catalog entry read from core. */
export interface CatalogEntry {
  id: string;
  title: string;
  sourcePath: string | null;
  sourceUrl: string | null;
  isDownloaded: boolean;
}

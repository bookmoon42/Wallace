import { create } from "zustand";
import type { CatalogEntry } from "../types";

/**
 * Global client state (Zustand).
 *
 * Holds the UI-visible mirror of core state + catalog. Actions mutate local
 * state; the custom hooks (useWallpaperControl, useCatalog) are responsible
 * for the actual invoke() calls to the Rust backend — the store itself is
 * backend-agnostic so it stays testable and simple.
 */
interface WallaceStore {
  // ---- State ----
  isPlaying: boolean;
  sourcePath: string | null;
  catalog: CatalogEntry[];

  // ---- Actions ----
  setPlaying: (playing: boolean) => void;
  setSourcePath: (path: string | null) => void;
  setCatalog: (entries: CatalogEntry[]) => void;
}

export const useWallaceStore = create<WallaceStore>((set) => ({
  isPlaying: false,
  sourcePath: null,
  catalog: [],

  setPlaying: (playing) => set({ isPlaying: playing }),
  setSourcePath: (path) => set({ sourcePath: path }),
  setCatalog: (entries) => set({ catalog: entries }),
}));

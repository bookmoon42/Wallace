import { invoke } from "@tauri-apps/api/core";
import { useWallaceStore } from "../store/useWallaceStore";
import type { CatalogEntry } from "../types";

/**
 * Catalog operations — refresh / count / entryAt via Tauri invoke.
 *
 * C1: the Rust backend has no #[tauri::command]s registered yet. These hooks
 * define the invoke contract; C2 wires the actual commands. Until then, calls
 * reject — we catch and log.
 */
export function useCatalog() {
  const setCatalog = useWallaceStore((s) => s.setCatalog);

  const refresh = async (): Promise<void> => {
    try {
      await invoke("wallace_catalog_refresh");
      const count = await invoke<number>("wallace_catalog_count");
      const entries: CatalogEntry[] = [];
      for (let i = 0; i < count; i++) {
        const entry = await invoke<CatalogEntry>("wallace_catalog_get", { index: i });
        entries.push(entry);
      }
      setCatalog(entries);
    } catch (e) {
      console.warn("[useCatalog] refresh — backend not wired:", e);
    }
  };

  return { refresh };
}

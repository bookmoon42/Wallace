import { invoke } from "@tauri-apps/api/core";
import { useWallaceStore } from "../store/useWallaceStore";

/**
 * Wallpaper control — play / pause / setSource via Tauri invoke.
 *
 * C1: the Rust backend has no #[tauri::command]s registered yet. These hooks
 * define the invoke contract; C2 wires the actual commands in main.rs. Until
 * then, calls will reject — we catch and log so the UI doesn't crash.
 */
export function useWallpaperControl() {
  const setPlaying = useWallaceStore((s) => s.setPlaying);
  const setSourcePath = useWallaceStore((s) => s.setSourcePath);

  const play = async (): Promise<void> => {
    try {
      await invoke("wallace_play");
      setPlaying(true);
    } catch (e) {
      console.warn("[useWallpaperControl] play — backend not wired:", e);
    }
  };

  const pause = async (): Promise<void> => {
    try {
      await invoke("wallace_pause");
      setPlaying(false);
    } catch (e) {
      console.warn("[useWallpaperControl] pause — backend not wired:", e);
    }
  };

  const setSource = async (path: string | null): Promise<void> => {
    try {
      await invoke("wallace_set_source", { path });
      setSourcePath(path);
      setPlaying(path !== null); // setSource implies intent to play
    } catch (e) {
      console.warn("[useWallpaperControl] setSource — backend not wired:", e);
    }
  };

  return { play, pause, setSource };
}

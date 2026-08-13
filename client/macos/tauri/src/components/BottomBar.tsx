import { useWallaceStore } from "../store/useWallaceStore";
import { useWallpaperControl } from "../hooks/useWallpaperControl";

interface BottomBarProps {
  onAddClick: () => void;
}

export function BottomBar({ onAddClick }: BottomBarProps): JSX.Element {
  const isPlaying = useWallaceStore((s) => s.isPlaying);
  const { play, pause } = useWallpaperControl();

  const togglePlay = (): void => {
    if (isPlaying) {
      void pause();
    } else {
      void play();
    }
  };

  return (
    <footer className="flex items-center justify-between px-5 py-3 bg-neu-bg">
      <button
        onClick={onAddClick}
        className="flex items-center gap-2 px-[18px] py-2.5 rounded-lg bg-neu-bg shadow-neu-extrude-sm text-neu-text text-sm font-medium transition-shadow active:shadow-neu-inset-sm hover:text-neu-accent"
      >
        <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" strokeWidth="2">
          <line x1="12" y1="5" x2="12" y2="19" />
          <line x1="5" y1="12" x2="19" y2="12" />
        </svg>
        Add
      </button>

      <button
        onClick={togglePlay}
        aria-label="Play/Pause"
        className="flex items-center justify-center w-12 h-12 rounded-full bg-neu-bg shadow-neu-extrude text-neu-accent transition-shadow active:shadow-neu-inset-sm hover:brightness-110"
      >
        {isPlaying ? (
          <svg viewBox="0 0 24 24" width="22" height="22" fill="currentColor">
            <rect x="6" y="4" width="4" height="16" />
            <rect x="14" y="4" width="4" height="16" />
          </svg>
        ) : (
          <svg viewBox="0 0 24 24" width="22" height="22" fill="currentColor">
            <polygon points="6,4 20,12 6,20" />
          </svg>
        )}
      </button>
    </footer>
  );
}

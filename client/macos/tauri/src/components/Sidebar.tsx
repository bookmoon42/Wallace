import { useWallaceStore } from "../store/useWallaceStore";

export function Sidebar(): JSX.Element {
  const catalog = useWallaceStore((s) => s.catalog);

  return (
    <aside className="hidden md:flex flex-col px-3 overflow-hidden">
      <div className="px-2 pt-2 pb-3">
        <span className="text-xs font-semibold uppercase tracking-wider text-neu-text-muted">
          Wallpapers
        </span>
      </div>
      <div className="flex-1 overflow-y-auto p-1">
        {catalog.length === 0 ? (
          <div className="flex flex-col items-center justify-center text-center py-8 px-4 mx-1 rounded-[10px] bg-neu-bg shadow-neu-inset-sm">
            <p className="text-sm font-medium text-neu-text mb-1">No wallpapers yet</p>
            <span className="text-xs text-neu-text-muted">Add a wallpaper to get started</span>
          </div>
        ) : (
          <div className="space-y-2">
            {catalog.map((entry) => (
              <div
                key={entry.id}
                className="px-3 py-2 rounded-lg bg-neu-bg shadow-neu-extrude-sm text-sm text-neu-text cursor-pointer transition-shadow active:shadow-neu-inset-sm"
              >
                {entry.title}
              </div>
            ))}
          </div>
        )}
      </div>
    </aside>
  );
}

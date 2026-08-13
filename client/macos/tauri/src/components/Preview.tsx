export function Preview(): JSX.Element {
  return (
    <section className="flex items-center justify-center p-5">
      <div className="w-full h-full rounded-2xl bg-neu-bg shadow-neu-inset flex items-center justify-center">
        <div className="flex flex-col items-center gap-3 text-neu-text-muted">
          <svg viewBox="0 0 24 24" width="48" height="48" fill="none" stroke="currentColor" strokeWidth="1.5">
            <rect x="3" y="3" width="18" height="18" rx="2" />
            <circle cx="8.5" cy="8.5" r="1.5" />
            <path d="M21 15l-5-5L5 21" />
          </svg>
          <span className="text-[13px]">Select a wallpaper to preview</span>
        </div>
      </div>
    </section>
  );
}

import { TopBar } from "./components/TopBar";
import { Sidebar } from "./components/Sidebar";
import { Preview } from "./components/Preview";
import { BottomBar } from "./components/BottomBar";

export default function App(): JSX.Element {
  const handleSettings = (): void => {
    // Placeholder — settings UI lands with C3.
    console.log("settings: not wired yet");
  };

  const handleAdd = (): void => {
    // Placeholder — C2 will wire this to the catalog (add local wallpaper).
    console.log("add: not wired yet");
  };

  return (
    <div className="grid grid-rows-[auto_1fr_auto] h-screen bg-neu-bg text-neu-text overflow-hidden select-none">
      <TopBar onSettingsClick={handleSettings} />
      <main className="grid grid-cols-1 md:grid-cols-[240px_1fr] overflow-hidden">
        <Sidebar />
        <Preview />
      </main>
      <BottomBar onAddClick={handleAdd} />
    </div>
  );
}

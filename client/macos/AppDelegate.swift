// AppDelegate.swift — menu-bar entry. Minimal UI: choose MP4, play, pause, quit.
// Talks to CoreBridge for intent; calls renderer directly for display selection
// (render-layer actual state, not core intent — same boundary as visibility).

import AppKit
import AVFoundation
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let core = CoreBridge()
    private let renderer = WallpaperRenderer()
    private var statusItem: NSStatusItem!
    private let cpuMonitor = CpuMonitor()
    private var cpuItem: NSMenuItem!
    private var displaysSubmenuItem: NSMenuItem!

    func applicationDidFinishLaunching(_ note: Notification) {
        // Wire core → render. Every state change re-applies to the renderer.
        core.onState { [weak self] state in
            self?.renderer.apply(state)
        }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(
            systemSymbolName: "rectangle.stack",
            accessibilityDescription: "Wallace"
        )
        statusItem.menu = buildMenu()
        // Drive CpuMonitor start/stop + Displays submenu refresh from menu open/close.
        statusItem.menu?.delegate = self
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        func item(_ title: String, _ action: Selector, _ key: String = "") -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
            i.target = self
            return i
        }
        menu.addItem(item("Choose MP4…", #selector(chooseMP4), "o"))
        menu.addItem(.separator())
        menu.addItem(item("Play",  #selector(play)))
        menu.addItem(item("Pause", #selector(pause)))

        // Displays submenu — one checkable item per NSScreen, rebuilt on each
        // menu open so it reflects current screens + active state.
        let displays = NSMenuItem(title: "Displays", action: nil, keyEquivalent: "")
        displays.submenu = NSMenu()
        menu.addItem(displays)
        displaysSubmenuItem = displays

        menu.addItem(.separator())
        // Read-only CPU% footer; title is refreshed live while the menu is open
        // (see NSMenuDelegate below). Disabled = gray, non-clickable label.
        let cpu = NSMenuItem(title: "CPU  —", action: nil, keyEquivalent: "")
        cpu.isEnabled = false
        menu.addItem(cpu)
        cpuItem = cpu
        menu.addItem(.separator())
        menu.addItem(item("Quit",  #selector(quit), "q"))
        return menu
    }

    /// Rebuild the Displays submenu from current screens + the renderer's active
    /// set. Called on every menuWillOpen so hotplug/selection changes are reflected.
    private func rebuildDisplaysSubmenu() {
        let submenu = NSMenu()
        let activeIDs = renderer.activeDisplayIDs
        for screen in NSScreen.screens {
            guard let displayID = screen.displayID else { continue }
            let frame = screen.frame
            let title = "\(screen.localizedName)  (\(Int(frame.width))×\(Int(frame.height)))"
            let row = NSMenuItem(title: title, action: #selector(toggleDisplay(_:)), keyEquivalent: "")
            row.target = self
            // Store the displayID in the item's tag (CGDirectDisplayID is UInt32 → Int).
            row.tag = Int(displayID)
            // Empty activeIDs = all screens active (default); else check membership.
            row.state = (activeIDs.isEmpty || activeIDs.contains(displayID)) ? .on : .off
            submenu.addItem(row)
        }
        displaysSubmenuItem.submenu = submenu
    }

    @objc private func chooseMP4() {
        let panel = NSOpenPanel()
        // UTType has no `.mp4` static member — resolve via filename extension.
        var types: [UTType] = [.movie, .quickTimeMovie]
        if let mp4 = UTType(filenameExtension: "mp4") { types.append(mp4) }
        panel.allowedContentTypes = types
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            // setSource implies intent to play (see core's set_source).
            core.setSource(url.path)
        }
    }
    @objc private func play()  { core.play() }
    @objc private func pause() { core.pause() }
    @objc private func quit()  { NSApp.terminate(nil) }

    /// Toggle a display on/off via its submenu checkbox item.
    @objc private func toggleDisplay(_ sender: NSMenuItem) {
        let displayID = CGDirectDisplayID(sender.tag)
        var ids = renderer.activeDisplayIDs
        // "all screens" mode (empty set) → convert to an explicit set before
        // removing one, otherwise empty would stay "all" and ignore the removal.
        if ids.isEmpty {
            ids = Set(NSScreen.screens.compactMap { $0.displayID })
        }
        if sender.state == .on {
            ids.remove(displayID)
            sender.state = .off
        } else {
            ids.insert(displayID)
            sender.state = .on
        }
        renderer.setActiveDisplays(ids)
    }

    func applicationWillTerminate(_ note: Notification) {
        // Clear the wallpaper so we don't leave a black desktop window behind.
        core.setSource(nil)
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        // Refresh the Displays submenu (screens may have changed since last open).
        rebuildDisplaysSubmenu()

        // Show the cached value instantly (or "—" if never sampled), then let
        // the 1s ticks refresh it live. Sampling stops on menuDidClose so no
        // timer runs while the menu is closed.
        // %.2f: % of total system capacity is small for a lightweight process
        // (a few ms/s ÷ core count); one decimal would round most values to 0.0%.
        cpuItem.title = cpuMonitor.lastPercentage.map { String(format: "CPU  %.2f%%", $0) } ?? "CPU  —"
        cpuMonitor.onSample = { [weak self] pct in
            self?.cpuItem.title = String(format: "CPU  %.2f%%", pct)
        }
        cpuMonitor.start()
    }

    func menuDidClose(_ menu: NSMenu) {
        cpuMonitor.stop()
    }
}

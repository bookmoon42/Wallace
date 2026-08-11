// AppDelegate.swift — menu-bar entry. Minimal UI: choose MP4, play, pause, quit.
// Talks to CoreBridge only; never touches the render layer directly.

import AppKit
import AVFoundation
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let core = CoreBridge()
    private let renderer = WallpaperRenderer()
    private var statusItem: NSStatusItem!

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
        menu.addItem(.separator())
        menu.addItem(item("Quit",  #selector(quit), "q"))
        return menu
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

    func applicationWillTerminate(_ note: Notification) {
        // Clear the wallpaper so we don't leave a black desktop window behind.
        core.setSource(nil)
    }
}

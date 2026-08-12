// WallpaperRenderer.swift — the macOS render layer.
//
// Subscribes to core state (via CoreBridge) and reflects it: load the source on
// the desktop window(s), play/pause per the intent.
//
// M2: multi-monitor (one window per NSScreen, rebuilt on screen-parameter
// change) + visibility-pause (pauses AVPlayer.rate locally when the desktop
// isn't visible — full-screen app / display sleep / screensaver — without
// writing back to core; core holds intent, render holds actual).
//
// Display selection: `activeDisplayIDs` is render-layer actual state (same
// boundary as visibility — NOT core intent). Empty set = all screens (the
// default before the user picks). Client sets it via `setActiveDisplays`.

import AppKit
import AVFoundation

/// Extracts the CGDirectDisplayID from an NSScreen's device description.
/// "NSScreenNumber" is not exposed as a typed constant in the Swift SDK, so we
/// use the raw string key. Shared across the render layer via internal access.
extension NSScreen {
    var displayID: CGDirectDisplayID? {
        let key = NSDeviceDescriptionKey(rawValue: "NSScreenNumber")
        let value = deviceDescription[key]
        if let id = value as? CGDirectDisplayID { return id }
        if let num = value as? NSNumber { return num.uint32Value }
        return nil
    }
}

final class WallpaperRenderer {
    private var windowsByDisplay: [CGDirectDisplayID: WallpaperWindow] = [:]
    private var currentURL: URL?
    private var coreIntentPlaying = false
    private let visibility = VisibilityMonitor()
    private var screenParamsObserver: NSObjectProtocol?

    /// Which displays to render on. Empty = ALL screens (default). Set by the
    /// client via `setActiveDisplays` — render-layer state, not core intent.
    private(set) var activeDisplayIDs: Set<CGDirectDisplayID> = []

    init() {
        visibility.onChange = { [weak self] in self?.updatePlayback() }
        visibility.start()
        // Rebuild windows when displays are connected/disconnected/resized.
        screenParamsObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.rebuildWindows()
        }
    }

    deinit {
        if let o = screenParamsObserver {
            NotificationCenter.default.removeObserver(o)
        }
    }

    /// Set which displays to render on. Empty = all screens. Rebuilds windows
    /// to match. Called by the client (AppDelegate) from the display picker.
    func setActiveDisplays(_ ids: Set<CGDirectDisplayID>) {
        activeDisplayIDs = ids
        rebuildWindows()
    }

    /// Apply a core state snapshot. Called on the main thread by CoreBridge.
    func apply(_ state: WallaceState) {
        guard let path = state.sourcePath else {
            teardown()
            coreIntentPlaying = false
            return
        }
        let url = URL(fileURLWithPath: path)
        ensureWindows()

        // Only (re)load when the source actually changed — a pure play/pause
        // toggle must not restart the video.
        if url != currentURL {
            for w in windowsByDisplay.values { w.play(url: url) }
            currentURL = url
        }
        coreIntentPlaying = state.isPlaying
        updatePlayback()
    }

    /// Actual play state per window = core intent AND desktop visible on that
    /// screen. Globally hidden (sleep/screensaver) pauses all; a full-screen app
    /// pauses only the occluded display(s).
    private func updatePlayback() {
        guard !windowsByDisplay.isEmpty else { return }
        if visibility.isGloballyHidden {
            for w in windowsByDisplay.values { w.pause() }
            return
        }
        let occluded = visibility.occludedDisplayIDs
        for (displayID, window) in windowsByDisplay {
            if coreIntentPlaying && !occluded.contains(displayID) {
                window.resume()
            } else {
                window.pause()
            }
        }
    }

    /// Reconcile windows with the current target-screen count. On mismatch
    /// (first call, screen hotplug, or activeDisplayIDs changed elsewhere),
    /// rebuild all.
    private func ensureWindows() {
        if windowsByDisplay.count != targetScreens().count {
            rebuildWindows()
        }
    }

    /// The screens we should be rendering on: all screens if
    /// `activeDisplayIDs` is empty (default), else only those in the set.
    private func targetScreens() -> [NSScreen] {
        if activeDisplayIDs.isEmpty { return NSScreen.screens }
        return NSScreen.screens.filter { screen in
            guard let id = screen.displayID else { return false }
            return activeDisplayIDs.contains(id)
        }
    }

    /// Tear down all windows and recreate one per target screen. If a source is
    /// loaded, (re)play it on every new window, then re-apply play/pause.
    private func rebuildWindows() {
        for w in windowsByDisplay.values {
            w.clear()
            w.orderOut(nil)
        }
        windowsByDisplay.removeAll()

        for screen in targetScreens() {
            guard let displayID = screen.displayID else { continue }
            let w = WallpaperWindow(screen: screen)
            w.orderFrontRegardless()
            if let url = currentURL {
                w.play(url: url)
            }
            windowsByDisplay[displayID] = w
        }
        updatePlayback()
    }

    private func teardown() {
        for w in windowsByDisplay.values {
            w.clear()
            w.orderOut(nil)
        }
        windowsByDisplay.removeAll()
        currentURL = nil
    }
}

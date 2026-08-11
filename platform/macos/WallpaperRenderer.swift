// WallpaperRenderer.swift — the macOS render layer.
//
// Subscribes to core state (via CoreBridge) and reflects it: load the source on
// the desktop window, play/pause per the intent.
//
// M1 scope: single screen (NSScreen.main). M2 adds per-NSScreen windows +
// screen-hotplug rebuild. M2 also adds visibility-pause — which stays IN this
// layer (mutates AVPlayer.rate locally, does NOT write back to the core: core
// holds intent, render holds actual).

import AppKit
import AVFoundation

final class WallpaperRenderer {
    private var window: WallpaperWindow?
    private var currentURL: URL?

    /// Apply a core state snapshot. Called on the main thread by CoreBridge.
    func apply(_ state: WallaceState) {
        guard let path = state.sourcePath else {
            teardown()
            return
        }
        let url = URL(fileURLWithPath: path)
        ensureWindow()

        // Only (re)load when the source actually changed — a pure play/pause
        // toggle must not restart the video.
        if url != currentURL {
            window?.play(url: url)
            currentURL = url
        }
        // Apply play/pause intent without reloading.
        if state.isPlaying { window?.resume() } else { window?.pause() }
    }

    private func ensureWindow() {
        guard window == nil, let screen = NSScreen.main else { return }
        let w = WallpaperWindow(screen: screen)
        w.orderFrontRegardless()
        window = w
    }

    private func teardown() {
        window?.clear()
        window?.orderOut(nil)
        window = nil
        currentURL = nil
    }
}

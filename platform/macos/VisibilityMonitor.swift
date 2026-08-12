// VisibilityMonitor.swift — tracks whether the desktop is visible on each screen.
//
// M2: the render layer pauses playback when the desktop isn't visible, to save
// decode + compositing work (WindowServer still composites every frame even when
// covered by a full-screen app). This stays IN the render layer: it mutates
// AVPlayer.rate locally and does NOT write back to core — core holds intent,
// render holds actual.
//
// Three independent reasons the desktop can be hidden:
//   1. System sleep / display sleep     → globally hidden, all screens
//   2. Screensaver / screen lock        → globally hidden, all screens
//   3. Full-screen app frontmost        → per-screen (only occluded displays)
//
// (1) and (2) are tracked as booleans via NSWorkspace + DistributedNotificationCenter.
// (3) is computed on-demand (when an app activates or Space changes) by checking
// whether the frontmost app has a window covering an entire NSScreen.

import AppKit
import CoreGraphics

final class VisibilityMonitor {
    /// Fired on the main thread whenever visibility state may have changed.
    var onChange: (() -> Void)?

    private var systemAsleep = false      // system sleep or display sleep
    private var screensaverActive = false // screensaver or screen lock

    private struct Observer {
        let token: NSObjectProtocol
        let center: NotificationCenter  // DistributedNotificationCenter is a subclass
    }
    private var observers: [Observer] = []

    /// True if ALL screens are hidden (sleep or screensaver). When true,
    /// `occludedDisplayIDs` returns empty — caller should pause everything.
    var isGloballyHidden: Bool { systemAsleep || screensaverActive }

    /// Display IDs covered by a full-screen app's frontmost window. Empty when
    /// no full-screen app is active, our own app is frontmost, or globally hidden.
    var occludedDisplayIDs: Set<CGDirectDisplayID> {
        guard !isGloballyHidden else { return [] }
        return fullScreenOccludedDisplays()
    }

    func start() {
        let ws = NSWorkspace.shared.notificationCenter
        let dist = DistributedNotificationCenter.default()

        // System sleep / wake
        add(ws, NSWorkspace.willSleepNotification) { [weak self] _ in
            self?.systemAsleep = true; self?.fire()
        }
        add(ws, NSWorkspace.didWakeNotification) { [weak self] _ in
            self?.systemAsleep = false; self?.fire()
        }
        // Display sleep / wake (distinct from system sleep — display can sleep
        // while the system runs, e.g. Energy Saver idle timeout).
        add(ws, NSWorkspace.screensDidSleepNotification) { [weak self] _ in
            self?.systemAsleep = true; self?.fire()
        }
        add(ws, NSWorkspace.screensDidWakeNotification) { [weak self] _ in
            self?.systemAsleep = false; self?.fire()
        }

        // Screensaver / screen lock (DistributedNotificationCenter)
        add(dist, Notification.Name("com.apple.screensaver.didstart")) { [weak self] _ in
            self?.screensaverActive = true; self?.fire()
        }
        add(dist, Notification.Name("com.apple.screensaver.didstop")) { [weak self] _ in
            self?.screensaverActive = false; self?.fire()
        }
        add(dist, Notification.Name("com.apple.screenIsLocked")) { [weak self] _ in
            self?.screensaverActive = true; self?.fire()
        }
        add(dist, Notification.Name("com.apple.screenIsUnlocked")) { [weak self] _ in
            self?.screensaverActive = false; self?.fire()
        }

        // Full-screen app activation / Space change → re-check per-screen occlusion.
        // (Our wallpaper windows join all Spaces, so Space changes alone don't hide
        // them — but a Space switch may land on one with a full-screen app.)
        add(ws, NSWorkspace.didActivateApplicationNotification) { [weak self] _ in self?.fire() }
        add(ws, NSWorkspace.activeSpaceDidChangeNotification) { [weak self] _ in self?.fire() }
    }

    deinit {
        for o in observers { o.center.removeObserver(o.token) }
    }

    private func fire() { onChange?() }

    private func add(_ center: NotificationCenter, _ name: Notification.Name,
                     _ handler: @escaping (Notification) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main, using: handler)
        observers.append(Observer(token: token, center: center))
    }

    /// Check whether the frontmost app (excluding us) has a window covering any
    /// entire NSScreen. Returns the display IDs of covered screens.
    ///
    /// A full-screen window covers the ENTIRE screen (including the menu bar
    /// area); a normal maximized window does not. We compute the intersection
    /// of the window rect with `CGDisplayBounds(displayID)` — both in the global
    /// CG coordinate space (top-left origin) — and require the intersection to
    /// cover ≥95% of the display. Comparing only width/height is NOT enough: a
    /// full-screen window on a 2560×1440 primary also satisfies width/height
    /// ≥ a 1920×1080 secondary, falsely occluding the secondary.
    private func fullScreenOccludedDisplays() -> Set<CGDirectDisplayID> {
        guard let frontmost = NSWorkspace.shared.frontmostApplication,
              frontmost.bundleIdentifier != Bundle.main.bundleIdentifier else {
            return []  // our own app frontmost (menu open) — we're never full-screen
        }
        let pid = frontmost.processIdentifier

        guard let windowInfos = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return [] }

        // Collect the frontmost app's window rects once (same set for every screen).
        var windowRects: [CGRect] = []
        for info in windowInfos {
            guard let ownerPID = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  ownerPID == pid else { continue }
            // as? CFDictionary is rejected (toll-free bridged → "always succeeds");
            // cast to NSDictionary first, then bridge to CFDictionary for the initializer.
            guard let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            windowRects.append(rect)
        }
        guard !windowRects.isEmpty else { return [] }

        var occluded = Set<CGDirectDisplayID>()
        for screen in NSScreen.screens {
            guard let displayID = screen.displayID else { continue }
            let displayBounds = CGDisplayBounds(displayID)  // same coord space as CGWindowBounds
            let area = displayBounds.width * displayBounds.height
            for rect in windowRects {
                let inter = rect.intersection(displayBounds)
                if inter.width * inter.height >= area * 0.95 {
                    occluded.insert(displayID)
                    break  // this screen is covered, check next
                }
            }
        }
        return occluded
    }
}

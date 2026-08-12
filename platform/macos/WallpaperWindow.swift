// WallpaperWindow.swift — desktop-layer window hosting a hardware-decoded AVPlayerLayer.
//
// The window sits ABOVE the static wallpaper, BELOW the desktop icons, and is
// click-through so icons stay interactive. This is the one genuinely OS-specific
// piece (per plan: "the only unexplored area"). If `.desktop` level misbehaves on
// a given macOS build, fall back to `Int(CGWindowLevelForKey(.desktopWindowLevel))`.

import AppKit
import AVFoundation

/// Layer-backed view that hosts an AVPlayerLayer as a sublayer.
final class PlayerView: NSView {
    let playerLayer = AVPlayerLayer()

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(playerLayer)
        // Fill the screen, preserving aspect ratio by cropping edges (wallpaper
        // should cover the full screen; letterboxing leaves visible black bars).
        // C3 will make this user-selectable (fit / fill / stretch).
        playerLayer.videoGravity = .resizeAspectFill
        // Size the layer NOW (to bounds) so a player attached before the first
        // layout pass never renders into a zero-size surface (which was
        // triggering a startup VRP -12852 render-pipeline error).
        playerLayer.frame = bounds
    }
    override func layout() {
        super.layout()
        playerLayer.frame = bounds
    }
}

final class WallpaperWindow: NSWindow {
    private let playerView = PlayerView()
    private var endObserver: NSObjectProtocol?

    private var playerLayer: AVPlayerLayer { playerView.playerLayer }

    init(screen: NSScreen) {
        // Call NSWindow's designated init. (The 5-arg `screen:` variant is a
        // convenience init and can't be called from a subclass; the contentRect
        // already positions the window on the target screen.)
        super.init(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        // Desktop layer: above the static wallpaper, below the desktop icons.
        // CGWindowLevelKey is imported as a rawValue struct (no named cases) and
        // kCGDesktopWindowLevel is a macro (not importable), so route through the
        // version-stable CGWindowLevelForKey() with the desktop key (index 2 =
        // kCGDesktopWindowLevelKey). Spike B validates on-screen placement.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(CGWindowLevelKey(rawValue: 2)!)))
        // Follow across Spaces; ignore Exposé.
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        // Never steal mouse events from the desktop/icons.
        ignoresMouseEvents = true
        hasShadow = false
        isOpaque = true
        backgroundColor = .black
        contentView = playerView
        // Ensure the layer matches the content rect before any play() (see PlayerView).
        playerView.playerLayer.frame = screen.frame
    }

    /// Load + loop a video. Plain AVPlayer + manual seek-to-zero on end, NOT
    /// AVPlayerLooper/AVQueuePlayer — those emitted recurring -128xx Fig errors
    /// (VRP/VMC/FigFilePlayer) in a loop even on a clean H.264 file.
    func play(url: URL) {
        clear()
        // TODO(revisit -12860): AVPlayer init here kicks off codec init, which on this
        // dev machine emits `<<<< FigFilePlayer >>>> signalled err=-12860` per loop.
        // Root cause (confirmed 2026-08-11): the OS media stack verifies codec signatures
        // against /private/var/db/DetachedSignatures, which is MISSING on this machine
        // (SIP-protected, system-managed). Verification fails → -12860 → graceful
        // fallback → playback works. Benign, and likely debug-env-only (terminal repro
        // showed zero). Re-verify ONCE we ship a standalone, signed/notarized client
        // product (not an Xcode debug run): if -12860 still appears for real users,
        // revisit; if it stays debug-only noise, close this out as a non-issue.
        let player = AVPlayer(url: url)
        player.isMuted = true
        player.actionAtItemEnd = .none
        playerLayer.player = player
        // Loop: when the item finishes, rewind and replay.
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: player.currentItem,
            queue: .main
        ) { _ in
            player.seek(to: .zero)
            player.play()
        }
        player.play()
    }

    func pause()  { playerLayer.player?.pause() }
    func resume() { playerLayer.player?.play() }

    func clear() {
        if let o = endObserver {
            NotificationCenter.default.removeObserver(o)
            endObserver = nil
        }
        playerLayer.player = nil
    }
}

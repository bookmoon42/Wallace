// CpuMonitor.swift — samples this process's own CPU utilization for live display.
//
// Uses proc_pidinfo(PROC_PIDTASKINFO) to read the process's cumulative CPU
// nanoseconds (user + system), then computes the delta over a 1s interval.
//
// Convention: % of TOTAL SYSTEM capacity (100% = all cores pegged). We divide
// the per-core delta by the core count, so a single-threaded process maxes out
// at ~100/cores %. Activity Monitor's "% CPU" column uses per-core instead —
// to match it, drop the `/ processorCount` below.
//
// Sampling runs only while start()..stop() — caller (AppDelegate) drives that
// from NSMenuDelegate menuWillOpen/menuDidClose, so no timer burns cycles when
// the menu is closed.

import Foundation
import Darwin   // proc_pidinfo, proc_taskinfo, PROC_PIDTASKINFO

final class CpuMonitor {
    private var timer: DispatchSourceTimer?
    private var prevTotalNs: UInt64 = 0
    private var prevUptime: Double = 0
    private var primed = false   // have we taken a baseline sample?
    // Constant for process lifetime; read once (cheap, but avoids per-tick work).
    private let processorCount = Double(ProcessInfo.processInfo.processorCount)

    /// Cached so the menu can show a value instantly on reopen, before the
    /// first 1s tick produces a fresh delta.
    private(set) var lastPercentage: Double?

    /// Fired on every tick (main thread) with the new % of one core.
    var onSample: ((Double) -> Void)?

    /// Begin sampling. Takes a baseline immediately (no callback yet — the
    /// first real % arrives after one interval), then fires onSample each second.
    func start() {
        guard timer == nil else { return }   // already running
        takeSample()   // baseline (sets prevTotalNs/prevUptime, no delta)
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now() + 1.0, repeating: 1.0)
        t.setEventHandler { [weak self] in self?.tick() }
        t.resume()
        timer = t
    }

    /// Stop sampling. Keeps lastPercentage cached for the next open.
    func stop() {
        timer?.cancel()
        timer = nil
        primed = false
    }

    private func tick() {
        guard primed else { return }
        let prevTotal = prevTotalNs
        let prevUp = prevUptime
        takeSample()
        let elapsed = prevUptime - prevUp
        guard elapsed > 0 else { return }
        let deltaSec = Double(prevTotalNs - prevTotal) / 1e9
        // % of total system capacity: per-core % / core count.
        let pct = (deltaSec / elapsed) * 100 / processorCount
        lastPercentage = pct
        onSample?(pct)
    }

    /// Read cumulative CPU ns + current uptime into prev*, mark primed.
    private func takeSample() {
        var info = proc_taskinfo()
        // proc_pidinfo returns bytes read; 0 / mismatch ⇒ unavailable.
        let n = proc_pidinfo(getpid(), PROC_PIDTASKINFO, 0, &info, Int32(MemoryLayout<proc_taskinfo>.size))
        if n > 0 {
            prevTotalNs = info.pti_total_user + info.pti_total_system
        }
        // Update uptime regardless so elapsed is wall-time-accurate even if
        // proc_pidinfo ever fails (keeps deltas from going negative/sky-high).
        prevUptime = ProcessInfo.processInfo.systemUptime
        primed = true
    }
}

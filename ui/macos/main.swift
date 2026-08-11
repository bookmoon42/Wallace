// main.swift — nib-less bootstrap for the menu-bar app (LSUIElement).
import AppKit

let app = NSApplication.shared
// Hold a strong reference: NSApplication.delegate is weak, so a bare
// AppDelegate() would be deallocated before the run loop starts.
let delegate = AppDelegate()
app.delegate = delegate
app.run()

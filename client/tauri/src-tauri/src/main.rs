// Wallace Tauri client — main interface shell (C1).
// No core integration yet; just the window + event loop. Functionality fills in
// with C2 (catalog browsing) and later milestones.

#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

fn main() {
    tauri::Builder::default()
        .run(tauri::generate_context!())
        .expect("error while running Wallace Tauri client");
}

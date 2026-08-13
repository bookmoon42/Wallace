// Wallace Tauri client — minimal interactivity (C1 shell).
// Buttons are placeholders for now; functionality fills in with C2+.

const playBtn = document.getElementById("play-btn");
const playIcon = playBtn.querySelector("svg");
let isPlaying = false;

playBtn.addEventListener("click", () => {
  isPlaying = !isPlaying;
  // Toggle between play (triangle) and pause (two bars) icons.
  if (isPlaying) {
    playIcon.innerHTML = '<rect x="6" y="4" width="4" height="16" /><rect x="14" y="4" width="4" height="16" />';
  } else {
    playIcon.innerHTML = '<polygon points="6,4 20,12 6,20" />';
  }
});

document.getElementById("add-btn").addEventListener("click", () => {
  // Placeholder — C2 will wire this to the catalog (add local wallpaper).
  console.log("add: not wired yet");
});

document.getElementById("settings-btn").addEventListener("click", () => {
  // Placeholder — settings UI lands with C3.
  console.log("settings: not wired yet");
});

/** @type {import('tailwindcss').Config} */
export default {
  content: ["./index.html", "./src/**/*.{ts,tsx}"],
  darkMode: "media",
  theme: {
    extend: {
      colors: {
        "neu-bg": "var(--neu-bg)",
        "neu-shadow-light": "var(--neu-shadow-light)",
        "neu-shadow-dark": "var(--neu-shadow-dark)",
        "neu-text": "var(--neu-text)",
        "neu-text-muted": "var(--neu-text-muted)",
        "neu-accent": "var(--neu-accent)",
      },
      boxShadow: {
        "neu-extrude": "var(--neu-shadow-extrude)",
        "neu-extrude-sm": "var(--neu-shadow-extrude-sm)",
        "neu-inset": "var(--neu-shadow-inset)",
        "neu-inset-sm": "var(--neu-shadow-inset-sm)",
      },
    },
  },
  plugins: [],
};

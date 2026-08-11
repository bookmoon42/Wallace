#!/bin/bash
# Build the Rust core staticlib and stage it where Xcode can link it.
# Runs as an xcodegen preBuildScript (before Swift compile/link), or manually.
set -euo pipefail

# Xcode Run-Script phases use a minimal PATH (/usr/bin:/bin:/usr/sbin:/sbin)
# that omits cargo's location, so cargo isn't found and the build fails with
# "Command PhaseScriptExecution failed". Prepend the usual install dirs:
# rustup (~/.cargo/bin), Homebrew Intel (/usr/local/bin), Homebrew ARM (/opt/homebrew/bin).
export PATH="$HOME/.cargo/bin:/usr/local/bin:/opt/homebrew/bin:$PATH"

# wallace/client/macos/build-rust.sh  ->  root is two levels up.
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CORE_DIR="$ROOT/core"
VENDOR_DIR="$ROOT/client/macos/vendor"

if ! command -v cargo >/dev/null 2>&1; then
  echo "[build-rust] ERROR: cargo not found. Install Rust: https://rustup.rs"
  exit 1
fi

# Host build (arm64 on Apple Silicon). Matches the Xcode ARCHS=arm64 setting in
# project.yml. For universal/x86_64 later: build both targets and `lipo -create`.
echo "[build-rust] building $CORE_DIR (host triple)"
cd "$CORE_DIR"
cargo build --release

mkdir -p "$VENDOR_DIR"
cp "target/release/libwallace_core.a" "$VENDOR_DIR/"
echo "[build-rust] staged libwallace_core.a -> $VENDOR_DIR"

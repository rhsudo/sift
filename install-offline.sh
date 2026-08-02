#!/usr/bin/env bash
# sift offline installer — installs from bundled wheels, no network required.
# Usage:
#   tar xzf sift-<version>-offline-<platform>.tar.gz
#   cd sift-<version>-offline-<platform>
#   bash install-offline.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WHEELS_DIR="$SCRIPT_DIR/wheels"
BROWSERS_DIR="$SCRIPT_DIR/browsers"
SIFT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/sift"
TOOL_BIN="${HOME}/.local/bin"

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m  ✓\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

# ── preflight ────────────────────────────────────────────────────────────────

[ -d "$WHEELS_DIR" ] || die "wheels/ directory not found — run from the extracted bundle"
command -v uv >/dev/null 2>&1 || die "uv is required but not found — install it first"

# ── venv ─────────────────────────────────────────────────────────────────────

PYTHON="$SIFT_HOME/bin/python"
if [ ! -x "$PYTHON" ]; then
  info "creating environment at $SIFT_HOME"
  uv venv --clear "$SIFT_HOME"
else
  ok "environment exists at $SIFT_HOME"
fi

# ── install from wheels ──────────────────────────────────────────────────────

info "installing from bundled wheels (no network)"
# lxml override is still needed: crawl4ai 0.8.7 metadata declares lxml~=5.3
# even though the bundled wheel is lxml==6.1.1.
_OVERRIDE=$(mktemp)
printf 'lxml==6.1.1\n' > "$_OVERRIDE"
uv pip install --quiet --python "$PYTHON" \
  --no-index --find-links="$WHEELS_DIR" \
  --override "$_OVERRIDE" \
  sift
rm -f "$_OVERRIDE"

# ── browsers ─────────────────────────────────────────────────────────────────

if [ -d "$BROWSERS_DIR" ]; then
  info "installing Chromium browser bundle"
  mkdir -p "$SIFT_HOME/browsers"
  cp -r "$BROWSERS_DIR"/* "$SIFT_HOME/browsers/"
  export PLAYWRIGHT_BROWSERS_PATH="$SIFT_HOME/browsers"
  ok "Chromium installed at $SIFT_HOME/browsers"
else
  printf '\033[1;33mnote:\033[0m no browsers/ directory — Chromium not installed\n'
  printf '  SearXNG scraping will fail without a browser.\n'
fi

# ── PATH / wrapper ───────────────────────────────────────────────────────────

mkdir -p "$TOOL_BIN"
ln -sf "$SIFT_HOME/bin/sift" "$TOOL_BIN/sift"
ok "linked $TOOL_BIN/sift → $SIFT_HOME/bin/sift"

case ":$PATH:" in
  *":$TOOL_BIN:"*) ;;
  *)
    printf '\n\033[1;33mnote:\033[0m add %s to your PATH:\n' "$TOOL_BIN"
    printf '  echo '\''export PATH="%s:$PATH"'\'' >> ~/.zshrc\n\n' "$TOOL_BIN"
    ;;
esac

info "done — try: sift --help"

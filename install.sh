#!/usr/bin/env bash
# sift installer
# Usage:
#   curl -LsSf https://raw.githubusercontent.com/roberthamel/sift/main/install.sh | bash
set -euo pipefail

# Private repo — SSH required (curl|bash only works on a host with the deploy key).
# Use ssh:// URL form: `git+ssh://` is what uv pip accepts (scp-style git@host:path fails).
REPO="ssh://git@github.com/rhsudo/sift.git"
SXNG_REPO="https://github.com/searxng/searxng"
# Pinned searxng commit — keep in sync with pyproject.toml [tool.uv.sources].
# SearxNG has zero git tags; this SHA is the only stable pin that exists.
SXNG_REV="e964708c004102ef20f9c80450169cd1a2d53f2c"
# Pinned sift commit — update when cutting a release. No git tags yet; pin to
# the latest known-good commit so install.sh doesn't drift to unreleased code.
SIFT_REV="225f65c4cace267ce086696687f4ab726bca825d"
SIFT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/sift"
TOOL_BIN="${HOME}/.local/bin"

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m  ✓\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

# ── uv ───────────────────────────────────────────────────────────────────────

if command -v uv >/dev/null 2>&1; then
  ok "uv found: $(uv --version)"
else
  info "uv not found — installing"
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
  command -v uv >/dev/null 2>&1 || \
    die "uv installed but not on PATH — open a new shell and re-run"
  ok "uv installed: $(uv --version)"
fi

# ── venv ─────────────────────────────────────────────────────────────────────

PYTHON="$SIFT_HOME/bin/python"
if [ ! -x "$PYTHON" ]; then
  info "creating environment at $SIFT_HOME"
  uv venv --clear "$SIFT_HOME"
else
  ok "environment exists at $SIFT_HOME"
fi

# ── searxng ──────────────────────────────────────────────────────────────────
# SearXNG is not on PyPI and its setup.py imports at build time, so we must
# pre-install its build deps and build with --no-build-isolation.
# Versions pinned to match searxng @ $SXNG_REV requirements.txt.
# Keep in sync with pyproject.toml [tool.uv.extra-build-dependencies].

info "installing searxng build dependencies"
uv pip install --quiet --python "$PYTHON" \
  "msgspec==0.21.1" "setuptools==83.0.0" "pyyaml==6.0.3" "babel==2.18.0" \
  "flask==3.1.3" "flask-babel==4.0.0" "jinja2==3.1.6" \
  "lxml==6.1.1" "pygments==2.20.0" "python-dateutil==2.9.0.post0" \
  "httpx[http2]==0.28.1" "httpx-socks[asyncio]==0.10.0" \
  "markdown-it-py==4.2.0" "isodate==0.7.2" "whitenoise==6.12.0" \
  "certifi==2026.5.20" "typing_extensions==4.15.0" "sniffio==1.3.1"

info "installing searxng @ $SXNG_REV"
uv pip install --quiet --python "$PYTHON" \
  --no-build-isolation \
  "git+$SXNG_REPO@$SXNG_REV"

# ── sift ─────────────────────────────────────────────────────────────────────

info "installing sift @ $SIFT_REV"
_OVERRIDE=$(mktemp)
printf 'lxml==6.1.1\n' > "$_OVERRIDE"
uv pip install --quiet --python "$PYTHON" \
  --override "$_OVERRIDE" \
  "git+$REPO@$SIFT_REV"
rm -f "$_OVERRIDE"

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

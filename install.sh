#!/usr/bin/env bash
#
# opencode installer for Linux and macOS.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/Vincent-LSA/opencode/dev/install.sh | bash
#
# Options (env vars):
#   OPENCODE_REPO         GitHub "owner/repo" to install from (default: Vincent-LSA/opencode)
#   OPENCODE_VERSION      Version to install, e.g. 1.0.180 (default: latest release)
#   OPENCODE_INSTALL_DIR  Where to place the binary (default: $HOME/.opencode/bin)
#   NO_MODIFY_PATH=1      Do not touch shell rc files
#
set -euo pipefail

REPO="${OPENCODE_REPO:-Vincent-LSA/opencode}"
VERSION="${OPENCODE_VERSION:-}"
INSTALL_DIR="${OPENCODE_INSTALL_DIR:-$HOME/.opencode/bin}"
NO_MODIFY_PATH="${NO_MODIFY_PATH:-}"

RED='\033[0;31m'; GREEN='\033[0;32m'; MUTED='\033[0;2m'; NC='\033[0m'
err() { echo -e "${RED}error:${NC} $*" >&2; exit 1; }
info() { echo -e "${MUTED}$*${NC}"; }

# --- 1. Detect OS and architecture -------------------------------------------
raw_os="$(uname -s)"
case "$raw_os" in
  Linux*)  os="linux" ;;
  Darwin*) os="darwin" ;;
  *) err "unsupported OS: $raw_os (use install.ps1 on Windows)" ;;
esac

arch="$(uname -m)"
case "$arch" in
  x86_64|amd64) arch="x64" ;;
  aarch64|arm64) arch="arm64" ;;
  *) err "unsupported architecture: $arch" ;;
esac

# macOS x64 binary running under Rosetta on Apple Silicon -> use arm64.
if [ "$os" = "darwin" ] && [ "$arch" = "x64" ]; then
  [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" = "1" ] && arch="arm64"
fi

# --- 2. Pick the right build variant (musl / baseline) -----------------------
target="$os-$arch"

# Older x64 CPUs without AVX2 need the "baseline" build.
if [ "$arch" = "x64" ]; then
  if [ "$os" = "linux" ] && ! grep -qwi avx2 /proc/cpuinfo 2>/dev/null; then
    target="$target-baseline"
  elif [ "$os" = "darwin" ] && [ "$(sysctl -n hw.optional.avx2_0 2>/dev/null || echo 0)" != "1" ]; then
    target="$target-baseline"
  fi
fi

# Alpine / musl libc gets the musl build.
if [ "$os" = "linux" ]; then
  if [ -f /etc/alpine-release ] || (command -v ldd >/dev/null 2>&1 && ldd --version 2>&1 | grep -qi musl); then
    target="$target-musl"
  fi
fi

ext="zip"; [ "$os" = "linux" ] && ext="tar.gz"
filename="opencode-$target.$ext"

# --- 3. Resolve the download URL ---------------------------------------------
if [ -z "$VERSION" ]; then
  # Download straight from the version-agnostic "latest" asset URL — this needs no
  # API call, so it works even when api.github.com is rate-limited or blocked.
  url="https://github.com/$REPO/releases/latest/download/$filename"
  info "Resolving latest release of $REPO ..."
  # Best-effort version label from the releases/latest redirect target (also API-free).
  # Never fatal: if it can't be read we still download from the URL above.
  resolved="$(curl -fsSLo /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest" 2>/dev/null || true)"
  VERSION="$(printf '%s' "$resolved" | sed -n 's#.*/tag/v\{0,1\}\([^/]*\)$#\1#p')"
  [ -n "$VERSION" ] || VERSION="latest"
else
  VERSION="${VERSION#v}"
  url="https://github.com/$REPO/releases/download/v$VERSION/$filename"
fi

# --- 4. Download, extract, install -------------------------------------------
command -v curl >/dev/null 2>&1 || err "'curl' is required"
if [ "$os" = "linux" ]; then command -v tar >/dev/null 2>&1 || err "'tar' is required"
else command -v unzip >/dev/null 2>&1 || err "'unzip' is required"; fi

info "Installing opencode $VERSION ($target) ..."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -f# -L -o "$tmp/$filename" "$url" \
  || err "download failed: $url
This usually means there is no release asset for $target yet, or $REPO has no releases.
Build from source instead (see INSTALL.md)."

if [ "$os" = "linux" ]; then tar -xzf "$tmp/$filename" -C "$tmp"
else unzip -q "$tmp/$filename" -d "$tmp"; fi

# The binary may sit at the archive root or under bin/.
bin="$(find "$tmp" -type f -name opencode | head -1)"
[ -n "$bin" ] || err "could not find 'opencode' inside the archive"

mkdir -p "$INSTALL_DIR"
mv "$bin" "$INSTALL_DIR/opencode"
chmod 755 "$INSTALL_DIR/opencode"

# --- 5. Add to PATH ----------------------------------------------------------
add_line="export PATH=\"$INSTALL_DIR:\$PATH\""
if [ -z "$NO_MODIFY_PATH" ] && [[ ":$PATH:" != *":$INSTALL_DIR:"* ]]; then
  case "$(basename "${SHELL:-bash}")" in
    zsh)  rc="$HOME/.zshrc" ;;
    fish) rc="$HOME/.config/fish/config.fish"; add_line="fish_add_path $INSTALL_DIR" ;;
    *)    rc="$HOME/.bashrc" ;;
  esac
  if [ -f "$rc" ] && ! grep -qF "$INSTALL_DIR" "$rc"; then
    { echo ""; echo "# opencode"; echo "$add_line"; } >> "$rc"
    info "Added opencode to \$PATH in $rc"
  fi
fi

echo -e "${GREEN}✓ opencode $VERSION installed to $INSTALL_DIR/opencode${NC}"
echo -e "${MUTED}Open a new terminal (or run: ${NC}export PATH=\"$INSTALL_DIR:\$PATH\"${MUTED}) then run:${NC} opencode"

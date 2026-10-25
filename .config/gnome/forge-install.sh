#!/usr/bin/env bash
# Install Forge (i3-like auto-tiling for GNOME) and configure Hyprland-style
# Alt-based hjkl/arrows. Workspaces (Alt+1..0) stay in keybinds.sh.
set -euo pipefail

EXT_UUID="forge@jmmaranan.com"
SHELL_MAJOR=$(gnome-shell --version | grep -oP '\d+' | head -1)
SCHEMA=/org/gnome/shell/extensions/forge
KEYS=$SCHEMA/keybindings

# --- Download the build matching the running GNOME Shell from extensions.gnome.org ---
# EGO lags behind new GNOME releases (it falls back to an older, "OUT OF DATE"
# build), so when it has no exact match, build from the GitHub main branch.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
download_path=$(curl -fsSL "https://extensions.gnome.org/extension-info/?uuid=$EXT_UUID&shell_version=$SHELL_MAJOR" |
  python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["download_url"] if sys.argv[1] in d["shell_version_map"] else "")' "$SHELL_MAJOR")
if [ -n "$download_path" ]; then
  curl -fsSL -o "$tmp/forge.zip" "https://extensions.gnome.org$download_path"
  gnome-extensions install --force "$tmp/forge.zip"
else
  echo "No Forge build for GNOME $SHELL_MAJOR on extensions.gnome.org, building from GitHub main..."
  sudo apt install -y make gettext libglib2.0-bin
  git clone -q --depth 1 https://github.com/forge-ext/forge.git "$tmp/forge"
  rm -rf "$HOME/.local/share/gnome-shell/extensions/$EXT_UUID"
  make -C "$tmp/forge" build install
fi

# --- Disable conflicting tiling extensions ---
gnome-extensions disable tiling-assistant@ubuntu.com    2>/dev/null || true
gnome-extensions disable tilingshell@ferrarodomenico.com 2>/dev/null || true
gnome-extensions disable pop-shell@system76.com          2>/dev/null || true

# --- Enable Forge (on Wayland the shell only loads it after a log out / log back in) ---
gnome-extensions enable "$EXT_UUID" 2>/dev/null ||
  gsettings set org.gnome.shell enabled-extensions \
    "$(gsettings get org.gnome.shell enabled-extensions | python3 -c "import ast,sys; l=ast.literal_eval(sys.stdin.read().replace('@as ','')); l+=[] if '$EXT_UUID' in l else ['$EXT_UUID']; print(l)")"

dw() { dconf write "$1" "$2"; }

# --- Look: Catppuccin sapphire border, small gaps, no gaps on a lone window ---
dw "$SCHEMA/window-gap-size"            "uint32 2"
dw "$SCHEMA/window-gap-hidden-on-single" "true"
dw "$SCHEMA/focus-border-color"         "'rgba(116, 199, 236, 1)'"
dw "$SCHEMA/focus-border-size"          "uint32 2"
dw "$SCHEMA/focus-on-hover-enabled"     "false"

# --- Focus (Alt + hjkl / arrows) ---
dw "$KEYS/window-focus-left"  "['<Alt>h', '<Alt>Left']"
dw "$KEYS/window-focus-down"  "['<Alt>j', '<Alt>Down']"
dw "$KEYS/window-focus-up"    "['<Alt>k', '<Alt>Up']"
dw "$KEYS/window-focus-right" "['<Alt>l', '<Alt>Right']"

# --- Move window in the tree (Alt+Shift + hjkl / arrows) ---
dw "$KEYS/window-move-left"  "['<Alt><Shift>h', '<Alt><Shift>Left']"
dw "$KEYS/window-move-down"  "['<Alt><Shift>j', '<Alt><Shift>Down']"
dw "$KEYS/window-move-up"    "['<Alt><Shift>k', '<Alt><Shift>Up']"
dw "$KEYS/window-move-right" "['<Alt><Shift>l', '<Alt><Shift>Right']"

# --- Swap with neighbour (Alt+Ctrl + hjkl) ---
dw "$KEYS/window-swap-left"  "['<Alt><Ctrl>h']"
dw "$KEYS/window-swap-down"  "['<Alt><Ctrl>j']"
dw "$KEYS/window-swap-up"    "['<Alt><Ctrl>k']"
dw "$KEYS/window-swap-right" "['<Alt><Ctrl>l']"

# --- Layout controls ---
dw "$KEYS/window-toggle-float"        "['<Alt>v']"
dw "$KEYS/window-toggle-always-float" "['<Alt><Shift>v']"
dw "$KEYS/con-split-layout-toggle"    "['<Alt>o']"
dw "$KEYS/prefs-tiling-toggle"        "['<Alt>y']"

echo "Done. Forge installed and configured."
echo "  Alt+hjkl/arrows focus, Alt+Shift+... move, Alt+Ctrl+hjkl swap."
echo "  Alt+V float, Alt+O split direction, Alt+Y tiling on/off, Super+. preferences."
echo "  Log out / log back in to load the extension."

#!/bin/bash

# Install omarchy-sandbox for the current user: the command, its app menu entry
# and icon, and the drag-handle shell plugin. Everything links back to this
# checkout, so later edits apply without reinstalling.

set -euo pipefail

SRC=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
BIN=$HOME/.local/bin/omarchy-sandbox
APPS=$HOME/.local/share/applications
ICONS=$HOME/.local/share/icons/hicolor

mkdir -p "$(dirname "$BIN")" "$APPS" "$ICONS/scalable/apps" "$HOME/.config/omarchy/plugins"

ln -sfn "$SRC/bin/omarchy-sandbox" "$BIN"
ln -sfn "$SRC/assets/omarchy-sandbox.svg" "$ICONS/scalable/apps/omarchy-sandbox.svg"
ln -sfn "$SRC/plugin" "$HOME/.config/omarchy/plugins/omarchy-sandbox"
# Exec gets the full path: apps launched from the menu may not have ~/.local/bin on PATH.
sed "s|@BIN@|$BIN|" "$SRC/assets/omarchy-sandbox.desktop" >"$APPS/omarchy-sandbox.desktop"

gtk-update-icon-cache "$ICONS" &>/dev/null || true
update-desktop-database "$APPS" &>/dev/null || true
omarchy plugin enable omarchy-sandbox >/dev/null

echo "Installed. Open Sandbox from the app grid (Super+Alt+Space), or run omarchy-sandbox."

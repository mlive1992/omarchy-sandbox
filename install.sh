#!/bin/bash

# Install omarchy-sandbox for the current user: the packages it needs, the
# command, its app grid entry and icon, and the drag-handle shell plugin.
# Everything links back to this folder (a checkout, or the copy that
# `omarchy plugin add` cloned), so later updates apply without reinstalling.

set -euo pipefail

SRC=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
BIN=$HOME/.local/bin/omarchy-sandbox
APPS=$HOME/.local/share/applications
ICONS=$HOME/.local/share/icons/hicolor
PLUGIN=$HOME/.config/omarchy/plugins/mlive1992.omarchy-sandbox

missing=()
for pkg in qemu-desktop virtiofsd; do
  pacman -Q "$pkg" &>/dev/null || missing+=("$pkg")
done
((${#missing[@]} == 0)) || omarchy pkg add "${missing[@]}"

mkdir -p "$(dirname "$BIN")" "$APPS" "$ICONS/scalable/apps" "$(dirname "$PLUGIN")"

ln -sfn "$SRC/bin/omarchy-sandbox" "$BIN"
ln -sfn "$SRC/assets/omarchy-sandbox.svg" "$ICONS/scalable/apps/omarchy-sandbox.svg"
# Exec gets the full path: apps launched from the menu may not have ~/.local/bin on PATH.
sed "s|@BIN@|$BIN|" "$SRC/assets/omarchy-sandbox.desktop" >"$APPS/omarchy-sandbox.desktop"

# Installed with `omarchy plugin add`, this folder already is the plugin.
# From a checkout, link the checkout in, unless another copy is installed there.
if [[ $(readlink -f "$PLUGIN") != "$SRC" ]]; then
  if [[ -e $PLUGIN && ! -L $PLUGIN ]]; then
    echo "Leaving the plugin installed at $PLUGIN as it is." >&2
  else
    ln -sfn "$SRC" "$PLUGIN"
  fi
fi

gtk-update-icon-cache "$ICONS" &>/dev/null || true
update-desktop-database "$APPS" &>/dev/null || true
# The shell only knows a plugin folder it has scanned; a fresh link needs a rescan.
omarchy-shell shell rescanPlugins &>/dev/null || true
omarchy plugin enable mlive1992.omarchy-sandbox >/dev/null

echo "Installed. Open Sandbox from the app grid (Super+Alt+Space), or run omarchy-sandbox."

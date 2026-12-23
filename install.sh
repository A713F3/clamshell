#!/bin/bash
# Builds Scallop from source and installs it to ~/Applications.
set -euo pipefail
cd "$(dirname "$0")"

APP="$HOME/Applications/Scallop.app"
SUDOERS=/etc/sudoers.d/scallop

if [ "$(id -u)" -eq 0 ]; then
  echo "Run without sudo: ./install.sh"; exit 1
fi

# Quit a running copy (it restores the display and sleep on exit)
if pkill -TERM -x Scallop; then sleep 3; fi
# Same for Clamshell, the old name of this app
if pkill -TERM -x Clamshell; then sleep 3; fi

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Swift compiler not found. Run this first: xcode-select --install"; exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Building..."
B="$TMP/Scallop.app/Contents"
mkdir -p "$B/MacOS" "$B/Resources"
xcrun swiftc -O -swift-version 5 Sources/*.swift -o "$B/MacOS/Scallop"
cp Resources/Info.plist "$B/Info.plist"
cp Resources/*.svg "$B/Resources/"
codesign --force --sign - "$TMP/Scallop.app"

# Allow only these two commands without a password
echo "Admin password needed once, for the sleep setting:"
echo "$(id -un) ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1" > "$TMP/sudoers"
sudo visudo -cf "$TMP/sudoers" >/dev/null
sudo install -o root -g wheel -m 0440 "$TMP/sudoers" "$SUDOERS"

# Remove an old Clamshell install
if [ -d "$HOME/Applications/Clamshell.app" ]; then
  sudo pmset -a disablesleep 0
  sudo rm -f /etc/sudoers.d/clamshell
  rm -rf "$HOME/Applications/Clamshell.app"
  defaults delete local.clamshell >/dev/null 2>&1 || true
fi

mkdir -p "$HOME/Applications"
rm -rf "$APP"
mv "$TMP/Scallop.app" "$APP"
open "$APP"
echo "Done. Look for the shell icon in the menu bar."

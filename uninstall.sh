#!/bin/bash
# Removes Clamshell and restores normal sleep.
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
  echo "Run without sudo: ./uninstall.sh"; exit 1
fi

# The app restores the display and sleep on exit
if pkill -TERM -x Clamshell; then sleep 3; fi

sudo pmset -a disablesleep 0
sudo rm -f /etc/sudoers.d/clamshell
rm -rf "$HOME/Applications/Clamshell.app"
echo "Removed."

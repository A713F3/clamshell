#!/bin/bash
# Clamshell'i kaldırır ve uyku ayarını normale döndürür.
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
  echo "sudo olmadan çalıştır: ./uninstall.sh"; exit 1
fi

# Kapanırken iç ekranı ve uykuyu geri açar
if pkill -TERM -x Clamshell; then sleep 3; fi

sudo pmset -a disablesleep 0
sudo rm -f /etc/sudoers.d/clamshell
rm -rf "$HOME/Applications/Clamshell.app"
echo "Kaldırıldı."

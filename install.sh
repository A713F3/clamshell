#!/bin/bash
# Clamshell'i kaynaktan derler ve ~/Applications içine kurar.
set -euo pipefail
cd "$(dirname "$0")"

APP="$HOME/Applications/Clamshell.app"
SUDOERS=/etc/sudoers.d/clamshell

if [ "$(id -u)" -eq 0 ]; then
  echo "sudo olmadan çalıştır: ./install.sh"; exit 1
fi

# Çalışan sürüm varsa kapat (kapanırken iç ekranı ve uykuyu geri açar)
if pkill -TERM -x Clamshell; then sleep 3; fi

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Swift derleyicisi yok. Önce şunu çalıştır: xcode-select --install"; exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Derleniyor..."
B="$TMP/Clamshell.app/Contents"
mkdir -p "$B/MacOS" "$B/Resources"
xcrun swiftc -O -swift-version 5 Sources/*.swift -o "$B/MacOS/Clamshell"
cp Resources/Info.plist "$B/Info.plist"
cp Resources/*.svg "$B/Resources/"
codesign --force --sign - "$TMP/Clamshell.app"

# Yalnızca bu iki komut şifresiz çalışabilsin
echo "Uyku komutu için yönetici şifresi gerekiyor (bir kez):"
echo "$(id -un) ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1" > "$TMP/sudoers"
sudo visudo -cf "$TMP/sudoers" >/dev/null
sudo install -o root -g wheel -m 0440 "$TMP/sudoers" "$SUDOERS"

mkdir -p "$HOME/Applications"
rm -rf "$APP"
mv "$TMP/Clamshell.app" "$APP"
open "$APP"
echo "Hazır: menü çubuğundaki kabuk simgesine bak."

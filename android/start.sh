#!/data/data/com.termux/files/usr/bin/bash
set -eu
umask 077
cd "$HOME/glucopulse"
export XDG_CONFIG_HOME="$HOME/.config"
state="$XDG_CONFIG_HOME/glucopulse-phone/desktop"
if [ "$(uname -m)" != aarch64 ]; then
 echo "Android ARM64 required"; exit 1
fi
chmod 700 glucopulse-phone
mkdir -p "$HOME/.termux/boot"
if [ "${1:-}" = boot ]; then
  sleep 12
  [ -s "$state" ] || exit 0
else
  cp start.sh "$HOME/.termux/boot/40-glucopulse"
  sed -i '2i set -- boot' "$HOME/.termux/boot/40-glucopulse"
  chmod 700 "$HOME/.termux/boot/40-glucopulse"
fi
exec 8>"$HOME/glucopulse/run.lock"
flock -n 8 || { echo "GlucoPulse is already running"; exit 1; }
if [ "${1:-}" = pair ] || [ ! -s "$state" ]; then
  echo 'Open the LOGIN link and use the same account as your desktop.'
  echo 'When the phone IP appears, enter the address from the desktop widget.'
  exec ./glucopulse-phone pair
fi
while true; do
  ./glucopulse-phone || true
  sleep 30
done

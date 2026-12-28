#!/bin/sh
set -eu
umask 077
here=$(cd "$(dirname "$0")" && pwd)
app=$HOME/.local/share/rex-house
state=$HOME/.config/rex-house
link=$HOME/.local/bin/rex-house
rex_config=${REX_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/rex/init.lua}
rex_folder=$(dirname "$rex_config")
ssh_config=$HOME/.ssh/config
ssh_line="Include $state/ssh_config"
lua_line='require("rex_house").setup()'
rex=$(command -v rex 2>/dev/null || true)
[ -n "$rex" ] || rex="/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"

reload() {
  [ ! -x "$rex" ] || "$rex" --autostart=false config reload >/dev/null 2>&1 || true
}

without() {
  [ -f "$1" ] || return 0
  grep -vxF "$2" "$1" >"$1.rex-house" || true
  cat "$1.rex-house" >"$1"
  rm -f "$1.rex-house"
}

stop_helper() {
  pid=$(cat "$state/tabs.lock/pid" 2>/dev/null || true)
  [ -z "$pid" ] || kill -TERM "-$pid" 2>/dev/null || true
}

if [ "${1:-}" = --uninstall ]; then
  stop_helper
  without "$ssh_config" "$ssh_line"
  without "$rex_config" "$lua_line"
  rm -rf "$app" "$link" "$rex_folder/rex_house.lua" "$state/ssh_config"
  reload
  echo "rex-house is removed. Your houses are still on house.dev, and your sessions are listed in $state/sessions."
  if [ -f "$rex_config" ] && grep -q rex_house "$rex_config"; then
    echo "Your own rex_house line is still in $rex_config. Remove it too."
  fi
  exit 0
fi

stop_helper
mkdir -p "$app" "$state" "$rex_folder" "$HOME/.local/bin" "$HOME/.ssh"
if [ "$here" != "$app" ]; then
  rm -rf "${app:?}/bin" "$app/lua" "$app/house"
  cp -R "$here/bin" "$here/lua" "$here/house" "$here/install.sh" "$app/"
fi
chmod 755 "$app/bin/rex-house"
ln -sf "$app/bin/rex-house" "$link"
cp "$app/lua/rex_house.lua" "$rex_folder/rex_house.lua"

cat >"$state/ssh_config" <<CONFIG
Host *.rex-house
  User user
  IdentityFile "$state/id_ed25519"
  IdentitiesOnly yes
  UserKnownHostsFile "$state/known_hosts"
  StrictHostKeyChecking yes
  ProxyCommand "$app/bin/rex-house" connect %n
  ServerAliveInterval 20
  ServerAliveCountMax 3
CONFIG

touch "$ssh_config"
if ! grep -qxF "$ssh_line" "$ssh_config"; then
  { echo "$ssh_line"; cat "$ssh_config"; } >"$ssh_config.rex-house"
  cat "$ssh_config.rex-house" >"$ssh_config"
  rm -f "$ssh_config.rex-house"
fi

touch "$rex_config"
if ! grep -q 'rex_house' "$rex_config"; then
  [ -z "$(tail -c 1 "$rex_config")" ] || echo >>"$rex_config"
  echo "$lua_line" >>"$rex_config"
fi

house=$(command -v house 2>/dev/null || true)
case "$house" in
  "" | "$HOME/.house/bin/house" | "$HOME/.local/bin/house" | "$HOME/bin/house" | /opt/homebrew/bin/house | /usr/local/bin/house | /usr/bin/house) ;;
  /*) grep -qs '^HOUSE=' "$state/config" || echo "HOUSE=$house" >>"$state/config" ;;
esac

echo "rex-house is installed. In Rex, open the command palette and choose House: New Session."
echo
"$link" doctor || true
reload

#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
unset REX_CONFIG XDG_CONFIG_HOME

try() {
  name=$1 home=$tmp/$1
  before_ssh=$([ ! -f "$home/.ssh/config" ] && echo none || cksum <"$home/.ssh/config")
  before_rex=$([ ! -f "$home/.config/rex/init.lua" ] && echo none || cksum <"$home/.config/rex/init.lua")
  HOME=$home sh "$here/install.sh" >/dev/null 2>&1 || fail "$name: install"
  HOME=$home sh "$here/install.sh" >/dev/null 2>&1 || fail "$name: second install"
  [ "$(head -1 "$home/.ssh/config")" = "Include $home/.config/rex-house/ssh_config" ] || fail "$name: ssh line"
  [ "$(grep -c rex_house "$home/.config/rex/init.lua")" = 1 ] || fail "$name: rex line"
  [ -x "$home/.local/bin/rex-house" ] || fail "$name: command"
  HOME=$home "$home/.local/bin/rex-house" help | grep -q 'rex-house new' || fail "$name: help"
  HOME=$home sh "$here/install.sh" --uninstall >/dev/null || fail "$name: uninstall"
  [ ! -e "$home/.local/bin/rex-house" ] && [ ! -e "$home/.config/rex/rex_house.lua" ] || fail "$name: files left"
  if [ "$before_ssh" != none ]; then
    [ "$(cksum <"$home/.ssh/config")" = "$before_ssh" ] || fail "$name: ssh config changed"
    [ "$(cksum <"$home/.config/rex/init.lua")" = "$before_rex" ] || fail "$name: rex config changed"
  fi
  echo "ok $name"
}

mkdir -p "$tmp/empty" "$tmp/used/.ssh" "$tmp/used/.config/rex"
printf 'Host work\n  User me\n' >"$tmp/used/.ssh/config"
printf 'rex.bind("cmd+k", "clear")\n' >"$tmp/used/.config/rex/init.lua"
try empty
try used

found() {
  name=$1 home=$tmp/$1 folder=$2
  mkdir -p "$home" "$folder" "$tmp/fake-$1" "$tmp/bin-$1"
  cp "$here/test/stand-in/house" "$folder/house"
  cp "$here/test/stand-in/rex" "$tmp/bin-$1/rex"
  HOME=$home FAKE=$tmp/fake-$1 PATH="$folder:$tmp/bin-$1:$PATH" sh "$here/install.sh" >/dev/null 2>&1 || fail "$name: install"
  env -i HOME="$home" FAKE="$tmp/fake-$1" PATH=/usr/bin:/bin "$home/.local/bin/rex-house" list >/dev/null || fail "$name: Rex cannot find house"
  grep -q 'config reload' "$tmp/fake-$1/rex.calls" || fail "$name: Rex was not told to read its config again"
  echo "ok $name"
}
found default-folder "$tmp/default-folder/.house/bin"
found own-folder "$tmp/tools"

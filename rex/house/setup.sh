#!/bin/bash
exec 3>&1 >"$HOME/.config/rex-house/setup.log" 2>&1
export PATH="$HOME/.local/bin:$PATH" XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
home=$HOME/.config/rex-house
fail() {
  echo "failed $*" >&3
  exit 1
}

mkdir -p "$HOME/.ssh" "$HOME/.local/bin"
chmod 700 "$HOME/.ssh"
touch "$HOME/.ssh/authorized_keys"
chmod 600 "$HOME/.ssh/authorized_keys"
grep -qxF "$(cat "$home/id_ed25519.pub")" "$HOME/.ssh/authorized_keys" || cat "$home/id_ed25519.pub" >>"$HOME/.ssh/authorized_keys"

if ! command -v rex >/dev/null 2>&1; then
  case "$(uname -m)" in
    x86_64) arch=amd64 ;;
    aarch64) arch=arm64 ;;
    *) fail "Rex has no build for $(uname -m). " ;;
  esac
  read -r url sum <<<"$(curl -fsSL --retry 3 https://blob.superlogical.com/api/releases/rex/stable |
    jq -r --arg f "rex-linux-$arch.tar.gz" '.artifacts[] | select(.filename == $f) | "\(.downloadUrl) \(.sha256)"')"
  [ -n "$sum" ] || fail "Rex could not be looked up from the house. "
  work=$(mktemp -d)
  curl -fsSL --retry 3 -o "$work/rex.tar.gz" "$url" || fail "Rex could not be downloaded in the house. "
  echo "$sum  $work/rex.tar.gz" | sha256sum -c --status || fail "The Rex download did not match its checksum. "
  tar -xzf "$work/rex.tar.gz" -C "$work" && install -m 755 "$work/rex" "$HOME/.local/bin/rex" || fail "Rex could not be installed in the house. "
  rm -rf "$work"
fi

socket=$XDG_RUNTIME_DIR/rex/server.sock
if ! rex --autostart=false api call session.list '{}' >/dev/null; then
  setsid nohup rex server run </dev/null >"$home/rex.log" 2>&1 &
  for _ in $(seq 1 100); do
    [ -S "$socket" ] && rex --autostart=false api call session.list '{}' >/dev/null && break
    sleep 0.1
  done
fi
[ -S "$socket" ] || fail "Rex did not start in the house. "

echo "key $(cut -d' ' -f1,2 /etc/ssh/ssh_host_ed25519_key.pub)" >&3
echo "socket $socket" >&3

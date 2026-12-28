# rex-house

Every [Rex](https://www.superlogical.com/rex) session gets its own [house](https://house.dev), a cloud computer with
Codex, Node, Python, Go and Docker already on it.

Pick **House: New Session** in Rex. The session opens right away, builds the house in front of you, and turns into a
terminal in it. Walk away and the house stops by itself. The disk stays, so you can wake it later from
**House: Sessions…**

## Install

You need [Rex](https://www.superlogical.com/rex/download), `jq` and the `house` command, signed in:

```sh
curl -fsSL https://house.dev/install | sh
house login
```

Then:

```sh
git clone https://github.com/AcasiaDev/house-integrations && sh house-integrations/rex/install.sh
```

No `sudo`. It copies itself to `~/.local/share/rex-house`, links `~/.local/bin/rex-house`, and adds one line to
`~/.config/rex/init.lua` and one to `~/.ssh/config`. To take all of that out again, run
`sh ~/.local/share/rex-house/install.sh --uninstall`. Your houses stay.

If something doesn't work, `rex-house doctor` tells you what's missing.

## Use it

**House: New Session** asks for a name. Leave it blank and you get a street address, like `4821-maple-st`.

**House: Sessions…** lists your sessions and any other houses you have. Open one, stop it or delete it.

There's a command too:

```sh
rex-house new api-fix                                # a new house and its session
rex-house new api-fix --environment team --run codex # from a House environment, with Codex running
rex-house list
rex-house open api-fix                               # wakes the house if it's stopped
rex-house open 247-maple-st                          # a house you already have
rex-house stop api-fix
rex-house delete api-fix --yes                       # the house and its disk, for good
ssh api-fix.rex-house                                # plain ssh works
```

New tabs and splits in a house's session open in the house. If you start a tab with a command of your own, like
`rex window new -- make`, it stays on your computer.

## Settings

For the palette, in `~/.config/rex/init.lua`:

```lua
require("rex_house").setup{
  environment = "team",     -- the House environment new houses start from
  ask_environment = true,   -- or ask every time
  size = "large",           -- small, default, large or xlarge
  from = "my-base",         -- start from a snapshot
  idle_minutes = 30,        -- 5 to 1440, 15 if you leave it out
  run = "codex",            -- run this in the first tab
  keys = { new = "cmd+shift+n", sessions = "cmd+shift+o" },
}
```

For the palette and the command, in `~/.config/rex-house/config`, one `KEY=value` per line: `ENVIRONMENT`, `SIZE`,
`FROM`, `IDLE_MINUTES`, `RUN`, `MARK` (the `⌂` before a session's name), `TABS=local` (always use plain ssh for tabs) and
`HOUSE` (where the `house` command is).

Want your repositories, keys and a setup script in every new house? Put them in a
[House environment](https://docs.house.dev/environments).

## Worth knowing

**When a house stops.** After 15 minutes with nothing typed or printed in any terminal and almost no CPU in use. An
open desktop or a running `house prompt` keeps it on. Stopping ends what's running and keeps the disk. A house you made
somewhere else keeps the stop time it already had.

**Rex 1.0 or 1.1.** On 1.1, tabs run on a Rex server in the house, so your programs keep going when your laptop sleeps
or the Wi-Fi drops. On 1.0 they run over ssh and end with the connection. After you wake a house on 1.1, its old tabs
can take up to half a minute to come back.

**Security.** The connection goes through the `house` command, so no port is opened on the house. The ssh key is made
just for this and stays in `~/.config/rex-house`. Your House sign-in is never copied into a house.

**Cost.** Same as any other house, billed by the second while it runs. See
[plans](https://docs.house.dev/plans-and-billing).

## Working on it

```sh
bash test/flow.sh        # every command, with a stand-in for house and rex
sh test/install.sh       # the installer, in throwaway home folders
python3 test/gate.py     # the connection inside the house
python3 test/terminal.py # a terminal gets the house's variables
```

MIT licence.

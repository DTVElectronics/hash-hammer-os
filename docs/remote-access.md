# Remote access (Tailscale)

`recipes-support/tailscale` installs Tailscale's official static arm64 programs. The
owner uses the Remote access page of the dashboard; nothing has to be typed.

## How it works

- `tailscaled.service` is enabled in every system, with
  `ConditionPathExists=/var/lib/tailscale`. The folder is not in the image, so nothing
  runs and nothing connects anywhere until the owner presses Connect: the page makes the
  folder and starts the service. A link in `/etc` would not do: hh-preinit gives a new
  system its own `/etc` links, and an update would switch remote access off.
- The login is in `/var/lib/tailscale` on the data partition. It stays over system
  updates; "Log out" and a factory reset remove it.
- No iptables program is on the miner: tailscaled sets its packet filter through
  nftables (`TS_DEBUG_FIREWALL_MODE=nftables`, kernel options in `hash-hammer.cfg`).
- networkd removes routes and rules it did not make; `networkd.conf` stops that.
- The page sets `--accept-dns=false`: the pool must be found when Tailscale has trouble.
- `TS_NO_LOGS_NO_SUPPORT=true`: no logs go to Tailscale.
- Mining goes first: tailscaled gets half the usual share of a busy processor, and it is
  stopped before the miner when the memory runs out.

## Security updates

tailscaled talks to the internet and cannot update itself (the system is read-only).
Look at <https://tailscale.com/security-bulletins> and raise the version with every
release: rename the recipe, put in the checksum from
`https://pkgs.tailscale.com/stable/tailscale_<version>_arm64.tgz.sha256`.

## Look for a fault

    systemctl status tailscaled; journalctl -u tailscaled
    tailscale status; tailscale netcheck
    ip rule; ip route show table 52

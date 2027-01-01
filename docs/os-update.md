# System updates (A/B)

The card holds two complete systems. One runs, the other one takes the next update.
If the new system does not work, the miner goes back to the old one by itself.
Settings, statistics and logs are on a partition of their own that both use.

## The card

| Partition | Size | Contents |
|---|---|---|
| loader partitions | 16 MB | U-Boot, as in meta-rockchip; `uboot_env` holds the start counters, twice |
| `hhsetup` | 16 MB, FAT | the owner's setup drive |
| `rootfsA` | 2 GB, ext4 | a system: Linux and the Hash Hammer programs. Never written while it runs |
| `rootfsB` | 2 GB, ext4 | the other system |
| `data` | the rest | settings, statistics, logs, identity, SSH keys |

The image file has `rootfsA` only. The first start (`hh-preinit`) gives it its full
size and makes `rootfsB` and `data`. It needs a card of 8 GB or more.

Cards written before 2026-12-29 have one large partition and cannot be converted:
save the settings (web page, Backup), write the new image, restore.

## Install an update

On the miner's web page: Settings, Firmware & updates. **Check now** looks for a newer
release of this repository, with test versions only when they are switched on. A
`.raucb` file from your computer goes under "For experts". The same page goes back to the
other system.

Or over SSH:

```bash
scp update.raucb hhadmin@<address>:
ssh hhadmin@<address> sudo hh-os-update install update.raucb --restart
ssh hhadmin@<address> sudo hh-os-update status    # what became of it
ssh hhadmin@<address> sudo hh-os-update go-back   # restart into the other system
```

The miner goes on mining while the file is checked and copied; it stops only for the
restart. The file is refused when the signature is not ours, when it is for another
board, or when a single block is damaged (all of it is read before anything is
written).

## What decides whether a new system stays

1. The boot loader (`recipes-bsp/u-boot/files/hash-hammer.env`) takes one try away at
   each start: 3 for a new system, 6 for a confirmed one. No tries left: the other
   system starts. This covers a missing or broken kernel, crashes and, with the
   hardware watchdog that the boot loader starts, hangs.
2. `hh-os-confirm` watches a **new** system: the web page answers and the miner is
   healthy, 90 seconds without a break, within 15 minutes. Then it is confirmed. If
   not, the miner restarts with the old system.
   It waits until the settings of the boot loader can be read: right after a start their
   partition can be missing for a moment (`scripts/test/confirm_test.sh`).
3. The new system never has to be better than the old one was: with a board fault
   before the update, the miner only has to answer.
4. A **confirmed** system is confirmed again at every start as soon as it is up. A
   hash board that fails later never brings back an old system.

`MINER-STATUS.txt` on the setup drive says when an update failed.

Only one update is installed at a time. `go-back` refuses a system without tries left: it
did not work, or it was not written completely.

## What belongs to the system and what to the owner

`hh-preinit` lays the owner's files over the read-only system (overlayfs, under
`/data/os`): `/etc`, `/var`, `/home`, `/root`, `/configs`.

- After a change of the system, files in `/etc` that the system brings itself are the
  system's again; changed ones are kept in `/data/os/etc-replaced`. Never touched:
  `/etc/hash-hammer`, the name, the identity, the time zone, and every file the owner
  added.
- Hash Hammer programs updated from the web page stay with the system they were
  installed on. A new system brings its own. So a system release must have the newest
  programs in it.
- The numbers of the system users are fixed (`HH_USER_IDS` in the image recipe): files
  on `data` keep the number, not the name.
- Settings are shared. An older system may have to read settings a newer one wrote.

If `data` cannot be used even after a repair, or comes out of the repair without the
settings, the system runs in memory and the miner stays **off**: it would mine with
default settings, for the default payout address. The web page still works; the card
needs a new image, better a new card.
`MINER-STATUS.txt` says so.

## Factory reset

`hh-factory-reset --yes` renames the partition `data` to `data-new` and restarts;
`hh-preinit` formats a partition of that name, as at the first start. So a power cut
leaves the old miner or a new one. Before the restart it overwrites the files with
settings, keys and the login of Tailscale, because formatting leaves the old contents on
the card. A card can still hold old copies in places only its own chip reaches; for
real secrets destroy the card. Both systems stay, miner software installed from the web
page goes.

## The button on the case

Between header pin 13 (GPIO3_A2) and 3.3 V (pin 17), never 5 V. The pull-down is in the
chip. `recipes-core/hash-hammer-button`: the kernel (`gpio-keys`) removes the bouncing,
udev starts `hh-button` when the board has the button.

| Let go after | |
|---|---|
| 5 s | restart |
| 20 s | factory reset |
| 30 s or more | nothing |

It acts only when the button is let go, and a button that is down at the start counts
only after it was let go: a short circuit never erases a miner. While it is held,
`/run/hash-hammer-button/state` tells the front panel what to show.

## Keys

An update file is signed with ECDSA P-384 (RAUC, CMS). The miner trusts one authority,
`ca.cert.pem`, which is built into the image.

- **Development:** `scripts/make-dev-keys.sh` makes an authority and a key in
  `dev-keys/` (not in git). The build warns that such an image must not be given to an
  owner.
- **Release:** `scripts/make-release-keys.sh <folder>` made the authority and the signing
  key, once. Their public halves are in `keys/release/`; the two `.key.pem` files belong
  to the owner and are never in git. `scripts/use-release-keys.sh <folder>` makes the next
  images trust this authority and signs their update file.

Changing the authority needs one update signed by the old one. That was done once: the
update file of 0.4.0 is signed with the development key, so that miners with
0.4.0-rc.1 to rc.6 take it. From 0.4.0 on a miner trusts the release authority only, and
later versions are signed with its key. A miner that goes back to a test version installs
the file of 0.4.0 again before a later one.

The boot loader partitions are never updated in the field: a failed write there
would need a USB cable and a PC. So a system brings its own kernel line and device
tree (`/boot/hh-boot.env`), and the boot loader only counts and loads.

## Build and test

`./build.sh hash-hammer-update` makes the image and
`hash-hammer-update-hash-hammer.raucb`, with the same system in both.

Tested in the emulator (2026-12-29) with the boot logic above: first start, updates in
both directions, missing kernel, crash at start, broken web page, wrong signature, wrong
board, damaged file, power cuts in the first start, during the installation and in the
first start of a new system, damaged counters, partition table and data partition.

Still to do on a real miner: the same update there, the watchdog (stop the kernel and
see the restart), and power cuts.

## Later

- Reading the update straight from a web server, and only the changed parts of it
  (RAUC can do both; the kernel is ready for the first).
- The owner's own authority, so that owners can install changed systems (GPLv3).

## The start logo of an upside-down miner

"Which way up" in the settings of the front panel turns its picture at once. The logo at the
start comes from the kernel, which knows its direction from the device tree. So each system
has a second device tree, `/boot/turned-<name>.dtb`, and `hh-panel-turn` tells the boot
loader (`hh_load_fdt`) to try that one first. It takes effect at the next start. A system
without that file starts with its normal one.

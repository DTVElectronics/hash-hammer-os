# Hash Hammer OS: OS update plan (A/B rootfs + /data + RAUC)

Status: **proposal, needs an owner decision before the first unit ships.**
Source: the 2026-10-17 review (`13-yocto-os.md`, "Recommended OS update
architecture"). Nothing here is implemented yet. It is an L-size change.

## Why this has to be decided before the first unit ships

Today the SD card is: Rockchip loader partitions + **one** ext4 root
(`rootfsA`), and `hash-hammer-growfs` grows `rootfsA` to 100 % of the card
on first boot (`hh-growroot`). Configs (`/etc/hash-hammer`), InfluxDB
(`/var/lib/hash-hammer/influxdb`), app OTA state and logs all live on that
one root filesystem.

So:

- There is no way to update the OS (kernel, glibc, OpenSSL, systemd, the
  Yocto stack) in the field. Only the per-app OTA (daemon/UI binaries)
  exists, and it never updates units or configs.
- Once a card has been grown to 100 %, adding a second root slot or a
  `/data` partition means reflashing it and losing its state. Every unit
  shipped with the current layout has to be reflashed by hand later.
- A power cut during an app OTA or a config write can damage the only
  root filesystem. Root is mounted rw from the cmdline and never fscked.

## Target layout

Loader partitions unchanged (`rockchip.wks`: loader1, v_storage, reserved*,
uboot_env, loader2, atf). After them:

| Partition | Size | FS | Mount | Contents |
|---|---|---|---|---|
| `rootfsA` | ~1.5 GB fixed | ext4, mounted **ro** | `/` | OS + apps, slot A |
| `rootfsB` | ~1.5 GB fixed | ext4, mounted **ro** | `/` | OS + apps, slot B |
| `data` | rest of card, grown on first boot | ext4 | `/data` | all mutable state |

The June image is 849 MB (InfluxDB is 175 MB), so 1.5 GB per slot leaves
room to grow. Check this after the image diet (distro conf, dropping x11
libs, perl, nfs, opkg).

`/data` holds everything that must survive an OS update:

- `/data/etc/hash-hammer` (hh_config.json, pools.json, chains.json,
  engine.env, InfluxDB admin token), bind-mounted or symlinked to
  `/etc/hash-hammer`
- `/data/lib/hash-hammer` (InfluxDB data, update-pending/, updates/,
  firstboot and retention stamps) mapped to `/var/lib/hash-hammer`
- `/data/log` (persistent journal, `HH_LOG_DIR`)
- SSH host keys, `/etc/machine-id` (so miner_uuid and hostname survive slot
  switches), the network config if anything is ever made configurable
- `trusted-keys.d/` (owner CA certificates, see Keys)

Growing: replace `hh-growroot` (grows the root to 100 %, `|| true` on every
step, writes its marker even on failure) with `systemd-repart` growing
`data` only, and verify the resulting size before stamping.

## Update mechanism: RAUC

- Add `meta-rauc`. meta-rockchip already has a working reference in
  `dynamic-layers/rk-rauc-demo/` (RAUC system.conf with rootfsA/B slots,
  U-Boot boot script, fstab, `rockchip-rauc-bundle.bb`), enabled with
  `RK_RAUC_DEMO`. Start from that, not from scratch.
- Bootloader integration: U-Boot **bootchooser** (`BOOT_ORDER`,
  `BOOT_A_LEFT`/`BOOT_B_LEFT` attempt counters) with
  `CONFIG_ENV_IS_IN_MMC` on the existing `uboot_env` partition
  (`MACHINE_FEATURES += "rk-u-boot-env"` gives `u-boot-fw-utils`). This
  replaces extlinux's single fixed `root=PARTLABEL=rootfsA`.
- Bundles: `verity` format, so only the changed blocks are downloaded and
  written (adaptive updates), signed by the vendor key.
- The bootloader partitions are **never** updated in the field. A bad
  loader write bricks the unit; recovery would need maskrom and a USB cable.

## Integration with the existing app OTA

- `hash-hammer-update-server` gets an `os` app type: download the bundle,
  `rauc install <bundle>`, reboot.
- Health gate: the existing rollback watchdog (`hash-hammer-rollback@`,
  health-grace window) runs after an OS update too. When healthy it calls
  `rauc status mark-good`. Otherwise it does nothing: bootchooser's attempt
  counter falls back to the previous slot after N failed boots.
- Apps: production path = apps are inside the rootfs and updated with the
  OS bundle (one artefact, one version, units and binaries in lockstep,
  which also fixes "app OTA never delivers unit fixes"). Per-app OTA stays
  for development, either writing to `/data/apps` with an overlay or
  disabled on production images. Decide which.

## Keys and GPLv3 installation information

- Keep the existing ed25519 outer signature on update bundles. Add the RAUC
  keyring: the vendor CA, plus any owner CA certificates the owner drops in
  `/data/trusted-keys.d`. GPLv3 s.6 "Installation Information": the owner
  must be able to install modified software on their unit, so the owner-CA
  enrolment path (via the paired UI) has to exist before shipping.
- This depends on the SSH/admin access model decision (separate).

## Factory reset and rescue

- Factory reset = wipe `/data` (from the UI, or from a long button press if
  hardware allows) and reboot. Firstboot provisioning recreates the token,
  identity and retention.
- Rescue: boot the other slot (bootchooser), or reflash the SD card.

## Order of work

1. Decide: slot size, apps in rootfs vs `/data/apps`, owner-CA enrolment
   UX, whether per-app OTA survives on production images.
2. wks with rootfsA/rootfsB/data; fstab with ro root; `/data` mounts and
   bind mounts; move firstboot stamps and the token to `/data`.
3. `systemd-repart` grow for `data`; remove `hash-hammer-growfs`.
4. meta-rauc + bootchooser + U-Boot env on `uboot_env`; bundle recipe.
5. update-server `os` type + rollback watchdog `mark-good`.
6. Hardware acceptance: fresh flash, OS update A to B, forced-bad update
   rollback, power cut at every update stage (15 cuts), factory reset.

Until step 2 lands, every unit flashed with the current single-partition
layout will need a manual reflash to get OS updates.

# Hash Hammer OS

The Linux system for Hash Hammer miners on a Radxa Zero 3E (RK3566): one SD card
image with the kernel, the miner software and its database.

| Part | Version |
|---|---|
| Yocto | 6.0.5 "wrynose" (supported until April 2030) |
| Linux | 6.18 (linux-yocto) |
| U-Boot | 2026.01 |
| WPE WebKit | 2.54, the browser for a monitor on HDMI (`docs/hdmi.md`) |
| Tailscale | 1.106.6, remote access, off until the owner connects (`docs/remote-access.md`) |
| Hash Hammer | 0.4.0, the signed release bundle named in `recipes-hashhammer/hash-hammer-bundle/` |

**State:** it mines on a real miner since 2026-12-29. The card has two systems and is
updated as a whole, from the web page of the miner (`docs/os-update.md`). 0.4.0 is the
first release for owners; the versions with `-rc` were test versions.

## Build

You need a Linux PC with about 150 GB free, 16 GB of memory and these packages
(Arch names; other systems call them nearly the same): `git python diffstat
chrpath rpcsvc-proto cpio wget lz4 zstd file gcc make patch`, and the locale
`en_US.UTF-8`.

```bash
layers/clone-all.sh             # fetches every layer at its pinned commit
scripts/make-dev-keys.sh        # once: keys for signing test updates
./build.sh hash-hammer-update   # hours the first time, minutes later
```

The signed Hash Hammer bundle is not downloaded by the build: copy
`hash-hammer-bundle-<version>-aarch64-unknown-linux-gnu.tar.gz` and its `.sha256` into
`downloads/hash-hammer-bundle/` first. It comes from `just release` in the
`hash-hammer` repository, or from a release there. The recipe checks the signature.

To try programs that are not released yet, build them in a clean `hash-hammer` checkout:

- quick: `scripts/dev-deploy.sh --build-only all` there, then
  `scripts/make-dev-bundle.sh <that checkout>` here;
- as in a release: `just release` there, then
  `scripts/use-test-bundle.sh <that checkout> <the bundle in its dist/>` here.

The next image has them, signed with a test key: never give it to an owner. Delete
`build/hash-hammer/conf/dev-bundle.conf` to go back to the release.

The images are in `build/hash-hammer/tmp/deploy/images/hash-hammer/`:

- `hash-hammer-image-hash-hammer.rootfs.wic.xz` and its `.sha256sum`: give this one to
  others. balenaEtcher and Raspberry Pi Imager write it as it is.
- `hash-hammer-update-hash-hammer.raucb`: the same system as an update file for a miner
  that runs already (`docs/os-update.md`).
- the image without `.xz`, for `bmaptool copy <image>.wic /dev/sdX` (faster).

For the first start on a board, `./build.sh hash-hammer-image-bringup` also makes an
image with a root shell on the serial console. It is for the workbench only; never
give it to an owner.

How to make a release: `docs/release.md`.

Don't edit recipes while a build runs. Keep `downloads/` and a second copy of it:
some sources disappear from the internet.

## Update a layer or a version

Change the commit in `layers/clone-all.sh`, run it, build everything, test the image
on a board, then commit the new number. `layers/clone-all.sh --check` lists layers
that are not at their commit. The build stops when a kernel option the miner needs is
missing (`HH_REQUIRED_KCONFIG` in the kernel recipe).

## Where things are

- `layers/meta-hash-hammer/`: everything that is ours; the other layers are fetched.
- `layers/meta-hash-hammer/files/wic/hash-hammer.wks`: the layout of the card.
- `recipes-bsp/u-boot`, `recipes-core/hash-hammer-ab`, `recipes-core/rauc`: the two
  systems on the card, the data partition, updates.
- `recipes-hashhammer/hash-hammer-firstboot`: name, identity and database key at the
  first start.
- `recipes-core/hash-hammer-ssh`: login with a key from the HHSETUP drive, and
  `MINER-STATUS.txt`, which the miner writes there 2 and 15 minutes after a start
  (address, does the miner run, last error).
- `recipes-graphics/hash-hammer-tv`: the page `/tv` on a monitor at HDMI, with the browser
  settings in `recipes-browser/` (`docs/hdmi.md`).
- `recipes-support/tailscale`: access from outside (`docs/remote-access.md`).
- `recipes-core/hash-hammer-button`: the button on the case (`docs/os-update.md`).
- `recipes-core/hash-hammer-os-conf`: limits, watchdog, restart after a crash.
- `recipes-core/hash-hammer-setup-readme`: the text an owner finds on that drive.

## License

GPL-3.0-only, see `LICENSE`. Patches for other projects keep the license of the
project they change.

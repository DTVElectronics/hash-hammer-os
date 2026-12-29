# Hash Hammer OS

The Linux system for Hash Hammer miners on a Radxa Zero 3E (RK3566): one SD card
image with the kernel, the miner software and its database.

| Part | Version |
|---|---|
| Yocto | 6.0.5 "wrynose" (supported until April 2030) |
| Linux | 6.18 (linux-yocto) |
| U-Boot | 2026.01 |
| Hash Hammer | the signed release bundle named in `recipes-hashhammer/hash-hammer-bundle/` |

**State:** first start on a real board on 2026-12-29 (network, front panel, chip
line, pool); before that tested in an emulator (restart, power cuts). See
`docs/os-update-plan.md` for what is still missing before cards are shipped.

## Build

You need a Linux PC with about 150 GB free, 16 GB of memory and these packages
(Arch names; other systems call them nearly the same): `git python diffstat
chrpath rpcsvc-proto cpio wget lz4 zstd file gcc make patch`, and the locale
`en_US.UTF-8`.

```bash
layers/clone-all.sh        # fetches every layer at its pinned commit
./build.sh                 # hours the first time, minutes later
```

The signed Hash Hammer bundle is not downloaded by the build: copy
`hash-hammer-bundle-<version>-aarch64-unknown-linux-gnu.tar.gz` and its `.sha256` into
`downloads/hash-hammer-bundle/` first. It comes from `just release` in the
`hash-hammer` repository, or from a release there. The recipe checks the signature.

The images are in `build/hash-hammer/tmp/deploy/images/hash-hammer/`:

- `hash-hammer-image-hash-hammer.rootfs.wic.xz` and its `.sha256sum`: give this one to
  others. balenaEtcher and Raspberry Pi Imager write it as it is.
- the same without `.xz`, for `bmaptool copy <image>.wic /dev/sdX` (faster).

For the first start on a board, `./build.sh hash-hammer-image-bringup` also makes an
image with a root shell on the serial console. It is for the workbench only; never
give it to an owner.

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
- `recipes-hashhammer/hash-hammer-firstboot`, `-growfs`: what happens at the first start.
- `recipes-core/hash-hammer-ssh`: login with a key from the HHSETUP drive, and
  `MINER-STATUS.txt`, which the miner writes there 2 and 15 minutes after a start
  (address, does the miner run, last error).
- `recipes-core/hash-hammer-os-conf`: limits, watchdog, restart after a crash.
- `recipes-core/hash-hammer-setup-readme`: the text an owner finds on that drive.

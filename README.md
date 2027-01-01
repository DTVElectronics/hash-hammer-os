# Hash Hammer OS

The complete system for a small Bitcoin miner: a DTV hash board with 4 or 8 BM1370 chips and
a Radxa Zero 3E. Write one file to an SD card, put it in, switch on. Everything else is
on a web page in your own network; no cloud, no account.

<p align="center">
  <img src="images/dashboard.png" width="760" alt="The page of a hash board in the dashboard: hashrate, power, temperatures and every chip" />
</p>

> [!WARNING]
> **The hash board does not switch itself off when it is too hot.** The program of the miner
> does it. A board with 8 chips draws 15 to 18 A at 12 V all the time: use a proper supply
> and give it air.

> [!IMPORTANT]
> **A new miner works for the Hash Hammer project until you set your own payout address** in
> the dashboard.

## Install

You need a hash board of version 3.2, a Radxa Zero 3E, a 12 V supply (at least 25 A for 8
chips), an SD card of 8 GB or more and a network cable.

1. Download `hash-hammer-os-<version>.img.xz` from the
   [latest release](https://github.com/DTVElectronics/hash-hammer-os/releases/latest).
2. Write it to the card with balenaEtcher or Raspberry Pi Imager. Do not unpack it.
   Everything on the card is erased.
3. **No front panel?** Put your public SSH key (a file ending in `.pub`) on the small drive
   `HHSETUP` of the card now. Without a screen you read the PIN for your browser over SSH,
   and login works with a key only (user `hhadmin`).
4. Put the card into the miner, connect the network cable, switch on, and wait about
   3 minutes.
5. Open `http://<address>` in a browser. The front panel shows the address; without one, look
   in your router for a device called `hh-` and six letters or digits.
6. Pair your browser and set your payout address. The page leads you through it.

**No web page?** Leave the miner on for 5 minutes, switch it off and put the card into a
computer. `MINER-STATUS.txt` on the drive `HHSETUP` says the address and what is wrong.

The full guide is in the miner: **Help** in the dashboard. It works without internet.

## Update

In the dashboard: **Settings › Firmware & updates › Check now**. Settings, pools and
statistics stay. The new system is written next to the old one, and the miner goes back to
the old one by itself if the new one does not work
([how that works](docs/os-update.md)).

Miners that run Radxa Debian (version 0.3.x) need a new card: save a backup there, and
restore it on the new one.

## What is tested

0.4.0 mines on a real miner with one and with two 8-chip boards. Updates, going back, damaged
files and power cuts are tested in an emulator. **Not tested on real boards:** 4-chip boards with this version,
more than two boards on one cable, and a power cut during an update. Each release says what
was tested.

---

The rest of this page is for developers.

## What is in it

| Part | Version |
|---|---|
| Yocto | 6.0.5 "wrynose" (supported until April 2030) |
| Linux | 6.18 (linux-yocto) |
| U-Boot | 2026.01 |
| WPE WebKit | 2.54, the browser for a monitor on HDMI |
| Tailscale | 1.106.6, remote access, off until the owner connects |
| Hash Hammer | 0.4.0, the signed release bundle named in `recipes-hashhammer/hash-hammer-bundle/` |

The documents: [system updates, factory reset, button, keys](docs/os-update.md),
[monitor on HDMI](docs/hdmi.md), [remote access](docs/remote-access.md),
[make a release](docs/release.md).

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
`downloads/hash-hammer-bundle/` first. The recipe checks its hash and its signature, so the
build of a released version needs the bundle of that version. With the source file of a
[release](https://github.com/DTVElectronics/hash-hammer-os/releases)
(`hash-hammer-<version>-source.tar.xz`) you build programs of your own; the second way
below puts them into an image.

To try programs that are not released yet, build them in a clean `hash-hammer` checkout:

- quick: `scripts/dev-deploy.sh --build-only all` there, then
  `scripts/make-dev-bundle.sh <that checkout>` here;
- as in a release: `just release` there, then
  `scripts/use-test-bundle.sh <that checkout> <the bundle in its dist/>` here.

The next image has them, signed with a test key, and trusts the development key for
updates: never give it to an owner. A miner with a released version refuses its update file,
so write it to a card. Delete
`build/hash-hammer/conf/dev-bundle.conf` to go back to the release.

The images are in `build/hash-hammer/tmp/deploy/images/hash-hammer/`:

- `hash-hammer-image-hash-hammer.rootfs.wic.xz` and its `.sha256sum`: give this one to
  others. balenaEtcher and Raspberry Pi Imager write it as it is.
- `hash-hammer-update-hash-hammer.raucb`: the same system as an update file for a miner
  that runs already ([system updates](docs/os-update.md)).
- the image without `.xz`, for `bmaptool copy <image>.wic /dev/sdX` (faster).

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
- `recipes-bsp/u-boot`, `recipes-core/hash-hammer-ab`, `recipes-core/rauc`: the two
  systems on the card, the data partition, updates.
- `recipes-hashhammer/hash-hammer-firstboot`: name, identity and database key at the
  first start.
- `recipes-core/hash-hammer-ssh`: login with a key from the HHSETUP drive, and
  `MINER-STATUS.txt`, which the miner writes there 2 and 15 minutes after a start
  (address, does the miner run, last error).
- `recipes-graphics/hash-hammer-tv`: the page `/tv` on a monitor at HDMI, with the browser
  settings in `recipes-browser/`.
- `recipes-support/tailscale`: access from outside.
- `recipes-core/hash-hammer-button`: the button on the case.
- `recipes-core/hash-hammer-os-conf`: limits, watchdog, restart after a crash.
- `recipes-core/hash-hammer-setup-readme`: the text an owner finds on that drive.

## License

GPL-3.0-only, see `LICENSE`. Patches for other projects keep the license of the
project they change.

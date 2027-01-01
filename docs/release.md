# Make a release

A release has **one version**: `DISTRO_VERSION`, the version of the Hash Hammer programs
in the image, and the tag `v<version>` are the same. The miner's web page compares the
tag with the version that runs, and takes the one file that ends in `.raucb`.

Versions: `0.4.0-rc.1`, `0.4.0-rc.2`, `0.4.0`. A version with `-rc` is published as a
**pre-release** on GitHub: miners see it only when the owner has switched on test versions.

1. In a clean checkout of `hash-hammer`, build the programs. For a version for owners,
   pack its source first (`scripts/source-archive.sh` there) and build from that file:
   ```bash
   HASH_HAMMER_VERSION=v0.4.0-rc.1 just release
   ```
2. Here, take them into the image:
   - test version: `scripts/use-release-keys.sh --back`, then
     `scripts/use-test-bundle.sh <that checkout> <bundle in its dist/>`;
   - for owners: sign the bundle with the release keys (`docs/release.md` of
     `hash-hammer`, with `--bridge`), copy it to `downloads/hash-hammer-bundle/`, set the
     version and the hash in the recipe `hash-hammer-bundle`, and run
     `scripts/use-release-keys.sh <folder with update.key.pem>`.
3. In `conf/distro/hash-hammer-os.conf` set `DISTRO_VERSION`, and `HH_CLOCK_START` to the
   day. Commit.
4. `./build.sh hash-hammer-update`
5. `scripts/make-release.sh <version> <hash-hammer commit> [<source file>]` collects the files in
   `release-<version>/` and stops when something does not fit together. A version without
   `-rc` must not trust the development key and must not have programs with a test key:

   | File | For |
   |---|---|
   | `….raucb` | the update, for a miner that runs already |
   | `….img.xz` | a new SD card |
   | `…-packages.txt`, `…-licenses.tar.xz` | what is in the image, and the license texts |
   | `…-sources.tar`, `SOURCE.txt` | the source of the GPL and LGPL programs, and the two commits |
   | `hash-hammer-…-source.tar.xz` | the source of the Hash Hammer programs; a version for owners must have it |
   | `SHA256SUMS` | the checksums |
6. Test it: write the card image, and install the `.raucb` on a miner with the release
   before.
7. Tag the commit `v<version>`, push, and publish the files on GitHub. The first lines of
   the notes are points (`- …`): the web page shows the first three.

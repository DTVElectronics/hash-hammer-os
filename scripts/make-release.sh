#!/usr/bin/env bash
# Collect the files of a release from the last build in release-<version>/:
#
#   scripts/make-release.sh <version> <hash-hammer commit in it> [<its source file>]
#
# The source file is what scripts/source-archive.sh of hash-hammer writes. A version for
# owners must have it.
#
# The version is DISTRO_VERSION and also the version of the Hash Hammer programs: the
# update page of a miner compares the release tag v<version> with the version that runs.
# It takes the one file ending in .raucb, so a release must have exactly one.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
version=${1:?usage: make-release.sh <version> <hash-hammer commit>}
commit=${2:?usage: make-release.sh <version> <hash-hammer commit>}
source=${3:-}
deploy=$here/build/hash-hammer/tmp/deploy
images=$deploy/images/hash-hammer
out=$here/release-$version
name=hash-hammer-os-$version

die() { echo "make-release.sh: $*" >&2; exit 1; }
[ ! -e "$out" ] || die "$out is there already"
[ -z "$(git -C "$here" status --porcelain)" ] || die "there are changes that are not committed"

# The image, the update file and the programs in them must be of this version.
rootfs=$(readlink -f "$images/hash-hammer-image-hash-hammer.rootfs.ext4")
update=$(readlink -f "$images/hash-hammer-update-hash-hammer.raucb")
card=$(readlink -f "$images/hash-hammer-image-hash-hammer.rootfs.wic.xz")
from_card() { debugfs -R "cat $1" "$rootfs" 2>/dev/null; }
build=$(from_card /usr/lib/os-release | sed -n 's/^BUILD_ID="\(.*\)"$/\1/p')
[ "${build%-*}" = "$version" ] || die "the last image is $build, not $version"
[ "$(basename "$card")" = "hash-hammer-image-hash-hammer.rootfs-${build##*-}.wic.xz" ] \
    || die "$(basename "$card") is not of the build $build"
[ "$update" -nt "$rootfs" ] || die "$(basename "$update") is older than the image"
grep -q "\"bundle_version\": *\"$version\"" <<< "$(from_card /opt/hash-hammer/manifest.json)" \
    || die "the Hash Hammer programs in the image are not $version"

# Who can sign updates for a miner with this image. It can never be taken back: every
# miner with the development authority takes updates from whoever has that key.
authority() { from_card /usr/lib/rauc/ca.cert.pem | openssl storeutl -noout -text -certs /dev/stdin | grep 'Subject:'; }
names=$(authority) || die "the image has no authority for updates (/usr/lib/rauc/ca.cert.pem)"
if [[ $version == *-* ]]; then
    ! grep -qi development <<< "$names" \
        || echo "NOTE: this version trusts the development key for updates. Publish it as a pre-release only."
else
    ! grep -qi development <<< "$names" \
        || die "the image trusts the development key for updates (docs/os-update.md, Keys)"
    [ ! -e "$here/build/hash-hammer/conf/dev-bundle.conf" ] \
        || die "the programs are signed with a test key: delete conf/dev-bundle.conf and build again"
    [ -n "$source" ] || die "a version for owners needs the source of its programs (third argument)"
fi
if [ -n "$source" ]; then
    [ -f "$source" ] && [ "$(basename "$source")" = "hash-hammer-$version-source.tar.xz" ] \
        || die "$source is not the file hash-hammer-$version-source.tar.xz"
fi

mkdir "$out"
[ -z "$source" ] || cp "$source" "$out/"
cp "$update" "$out/$name.raucb"
cp "$card" "$out/$name.img.xz"
cp "$(readlink -f "$images/hash-hammer-image-hash-hammer.rootfs.manifest")" "$out/$name-packages.txt"

# Licence texts, and the source of the GPL and LGPL programs in the image with our
# patches and recipes. Left out: tools that only run on the build PC, and the bundle of
# prebuilt Hash Hammer programs, whose source is the commit named in SOURCE.txt.
# (-h: the folder of the image is a link with the full path on this PC.)
tar -C "$deploy" --owner=0 --group=0 -h --exclude='*-bringup-*' --exclude='*.rootfs-2*' \
    -cJf "$out/$name-licenses.tar.xz" licenses/allarch licenses/cortexa55 licenses/hash_hammer
cat > "$out/SOURCE.txt" <<END
Hash Hammer OS $version, build $build
hash-hammer-os commit $(git -C "$here" rev-parse HEAD)
hash-hammer commit $commit
END
tar -C "$deploy" --owner=0 --group=0 --exclude='hash-hammer-bundle-*' \
    -cf "$out/$name-sources.tar" sources/aarch64-oe-linux sources/allarch sources/allarch-oe-linux
(cd "$out" && sha256sum -- * > SHA256SUMS)
ls -l "$out"

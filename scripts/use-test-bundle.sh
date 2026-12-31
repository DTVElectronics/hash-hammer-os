#!/usr/bin/env bash
# Put a bundle of the Hash Hammer programs into the next images, signed with the test
# key of this PC (dev-keys/):
#
#   scripts/use-test-bundle.sh <hash-hammer checkout> <bundle.tar.gz>
#
# The bundle comes from `just release` of that checkout. Such an image is for tests: the
# build warns that it must not be given to an owner. Back to the release named in the
# recipe: delete build/hash-hammer/conf/dev-bundle.conf.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
usage="usage: use-test-bundle.sh <hash-hammer checkout> <bundle.tar.gz>"
src=$(cd "${1:?$usage}" && pwd)
from=${2:?$usage}
conf=$here/build/hash-hammer/conf
dl=$here/downloads/hash-hammer-bundle
bundle=$(basename "$from")
version=${bundle#hash-hammer-bundle-}
version=${version%-aarch64-unknown-linux-gnu.tar.gz}
[ "$bundle" = "hash-hammer-bundle-$version-aarch64-unknown-linux-gnu.tar.gz" ] \
    || { echo "use-test-bundle.sh: $bundle is not a bundle of programs" >&2; exit 1; }

key=$here/dev-keys/dev-bundle.key.pem
if [ ! -f "$key" ]; then
    mkdir -p "$here/dev-keys"
    (umask 077; openssl genpkey -algorithm ED25519 -out "$key")
fi
mkdir -p "$dl" "$conf"
cp "$from" "$dl/$bundle"
bash "$src/scripts/sign-bundle.sh" "$dl/$bundle" "$key"
# The raw 32 bytes in base64, like vendor-release.pub.
openssl pkey -in "$key" -pubout -outform DER | tail -c 32 | base64 > "$dl/dev-bundle.pub"

cat > "$conf/dev-bundle.conf" <<END
# Written by scripts/use-test-bundle.sh: programs signed with a test key, not for owners.
HH_BUNDLE_VERSION = "$version"
HH_BUNDLE_SHA256 = "$(sha256sum "$dl/$bundle" | cut -d' ' -f1)"
HH_BUNDLE_KEY = "dev-bundle.pub"
END
grep -qs '^include conf/dev-bundle.conf' "$conf/auto.conf" || echo 'include conf/dev-bundle.conf' >> "$conf/auto.conf"
echo "the next build uses $dl/$bundle"

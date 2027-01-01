#!/usr/bin/env bash
# The next images are for owners: they trust the release authority (keys/release/), and the
# update file is signed with the owner's key.
#
#   scripts/use-release-keys.sh <folder with update.key.pem>   see make-release-keys.sh
#   scripts/use-release-keys.sh --for-test-versions            only for 0.4.0
#   scripts/use-release-keys.sh --back                         development keys again
#
# --for-test-versions: the image is the same, but its update file is signed with the
# development key. Miners with a test version trust only that one, so this is how they get
# to the release authority. New cards do not need the update file of their own version.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
what=${1:?usage: use-release-keys.sh <folder> | --for-test-versions | --back}
conf=$here/build/hash-hammer/conf
if [ "$what" = --back ]; then
    rm -f "$conf/release-keys.conf"; echo "the next images trust the development key"; exit 0
fi
pub=$here/keys/release
if [ "$what" = --for-test-versions ]; then
    key=$here/dev-keys/dev-update.key.pem cert=$here/dev-keys/dev-update.cert.pem
    authority=$here/dev-keys/ca.cert.pem
else
    key=$(cd "$what" && pwd)/update.key.pem cert=$pub/update.cert.pem authority=$pub/ca.cert.pem
fi
openssl verify -CAfile "$authority" "$cert" >/dev/null
[ "$(openssl pkey -in "$key" -pubout)" = "$(openssl x509 -in "$cert" -noout -pubkey)" ] \
    || { echo "use-release-keys.sh: $key is not the key of $cert" >&2; exit 1; }
mkdir -p "$conf"
cat > "$conf/release-keys.conf" <<END
# Written by scripts/use-release-keys.sh.
HH_OS_KEYS = "$pub"
RAUC_KEY_FILE = "$key"
RAUC_CERT_FILE = "$cert"
END
rm -f "$conf/dev-bundle.conf"
grep -qs '^include conf/release-keys.conf' "$conf/auto.conf" || echo 'include conf/release-keys.conf' >> "$conf/auto.conf"
echo "the next images trust $pub/ca.cert.pem; the update file is signed with $cert"

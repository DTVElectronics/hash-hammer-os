#!/usr/bin/env bash
# Make the OWNER's keys for signing OS update files, once:
#
#   scripts/make-release-keys.sh <folder>
#
# <folder> is not in a git checkout, and belongs on an encrypted stick. It gets
#   ca.key.pem      the authority. Needed only to make another signing key. Every miner
#                   trusts it, and that can only be changed with an update it signed.
#   update.key.pem  signs the update files
#   ca.cert.pem, update.cert.pem   the public halves; they go to keys/release/ here
# Lose both .key.pem files and no miner can be updated any more: keep two copies.
set -euo pipefail
dir=${1:?usage: make-release-keys.sh <folder>}
[ ! -e "$dir/ca.cert.pem" ] || { echo "$dir has keys already, nothing done"; exit 0; }
here=$(cd "$(dirname "$0")/.." && pwd)
umask 077
mkdir -p "$dir"
cd "$dir"
! git rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || { echo "make-release-keys.sh: $dir is in a git checkout" >&2; exit 1; }
key() { openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-384 -out "$1"; }
# Valid from the earliest time the clock of a miner can show (HH_CLOCK_START), so that a
# miner that never had the right time takes an update too.
start=$(sed -n 's/^HH_CLOCK_START = "\([0-9]*\)"$/\1/p' "$here/layers/meta-hash-hammer/conf/distro/hash-hammer-os.conf")
from=$(date -u -d "@$start" +%Y%m%d%H%M%SZ)
until=$(date -u -d "@$((start + 30 * 365 * 86400))" +%Y%m%d%H%M%SZ)

key ca.key.pem
openssl req -x509 -new -key ca.key.pem -sha384 -not_before "$from" -not_after "$until" -out ca.cert.pem \
    -subj "/O=Hash Hammer/CN=Hash Hammer OS Release Authority" \
    -addext "basicConstraints=critical,CA:TRUE,pathlen:0" -addext "keyUsage=critical,keyCertSign,cRLSign"
key update.key.pem
openssl req -new -key update.key.pem -sha384 -subj "/O=Hash Hammer/CN=Hash Hammer OS Updates" |
    openssl x509 -req -CA ca.cert.pem -CAkey ca.key.pem -sha384 -not_before "$from" -not_after "$until" -out update.cert.pem \
        -extfile <(printf '%s\n' "basicConstraints=critical,CA:FALSE" \
            "keyUsage=critical,digitalSignature" "extendedKeyUsage=critical,codeSigning" \
            "subjectKeyIdentifier=hash" "authorityKeyIdentifier=keyid")
openssl verify -CAfile ca.cert.pem update.cert.pem
echo "release keys are in $dir"

#!/usr/bin/env bash
# Make the DEVELOPMENT keys for signing OS update files, once, in dev-keys/ (not in
# git). Images built here trust them. A release image must trust the owner's
# release authority instead: put its ca.cert.pem in another folder and set
# HH_OS_KEYS, RAUC_KEY_FILE and RAUC_CERT_FILE in local.conf (docs/os-update.md).
set -euo pipefail
dir=${1:-$(dirname "$0")/../dev-keys}
[ ! -e "$dir/ca.cert.pem" ] || { echo "$dir has keys already, nothing done"; exit 0; }
umask 077
mkdir -p "$dir"
cd "$dir"
key() { openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-384 -out "$1"; }

key dev-ca.key.pem
openssl req -x509 -new -key dev-ca.key.pem -sha384 -days 10950 -out ca.cert.pem \
    -subj "/O=Hash Hammer/CN=Hash Hammer OS Development Authority" \
    -addext "basicConstraints=critical,CA:TRUE,pathlen:0" -addext "keyUsage=critical,keyCertSign,cRLSign"
key dev-update.key.pem
openssl req -new -key dev-update.key.pem -sha384 -subj "/O=Hash Hammer/CN=Hash Hammer OS Development Updates" |
    openssl x509 -req -CA ca.cert.pem -CAkey dev-ca.key.pem -sha384 -days 10950 -out dev-update.cert.pem \
        -extfile <(printf '%s\n' "basicConstraints=critical,CA:FALSE" \
            "keyUsage=critical,digitalSignature" "extendedKeyUsage=critical,codeSigning" \
            "subjectKeyIdentifier=hash" "authorityKeyIdentifier=keyid")
openssl verify -CAfile ca.cert.pem dev-update.cert.pem
echo "development keys are in $dir"

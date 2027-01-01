#!/usr/bin/env bash
# make-release.sh with a small image of its own: bash scripts/test/make_release_test.sh
# Needs mke2fs and debugfs (e2fsprogs) and openssl.
set -euo pipefail
here=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fails=0
check() { if eval "$2"; then echo "ok   - $1"; else echo "FAIL - $1"; sed 's/^/     /' "$T/out"; fails=$((fails + 1)); fi; }

ca() { # <file> <name>
    openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-384 -nodes -keyout /dev/null -days 1 \
        -subj "/O=Test/CN=$2" -out "$1" 2>/dev/null
}
ca "$T/dev.pem" "Hash Hammer OS Development Authority"
ca "$T/owner.pem" "Release Authority"
cat "$T/dev.pem" "$T/owner.pem" > "$T/both.pem"

# project <version> <authority file>: a checkout with the results of a build
project() {
    P=$T/p; rm -rf "$P"; mkdir -p "$P/scripts" "$P/build/hash-hammer/conf"
    cp "$here/scripts/make-release.sh" "$P/scripts/"
    echo 'build/
release-*/' > "$P/.gitignore"
    git -C "$P" init -q; git -C "$P" add -A
    git -C "$P" -c user.name=t -c user.email=t@example.com commit -qm t
    d=$P/build/hash-hammer/tmp/deploy; i=$d/images/hash-hammer; r=$T/root; rm -rf "$r"
    mkdir -p "$i" "$r/usr/lib/rauc" "$r/opt/hash-hammer" "$d"/licenses/{allarch,cortexa55,hash_hammer} \
        "$d"/sources/{aarch64-oe-linux,allarch,allarch-oe-linux}
    echo "BUILD_ID=\"$1-20260101000000\"" > "$r/usr/lib/os-release"
    echo "{\"bundle_version\": \"$1\"}" > "$r/opt/hash-hammer/manifest.json"
    cp "$2" "$r/usr/lib/rauc/ca.cert.pem"
    n=hash-hammer-image-hash-hammer.rootfs
    mke2fs -q -t ext4 -d "$r" "$i/$n.ext4" 4M
    echo card > "$i/$n-20260101000000.wic.xz"; ln -s "$n-20260101000000.wic.xz" "$i/$n.wic.xz"
    echo list > "$i/$n.manifest"
    touch -d '1 minute' "$i/hash-hammer-update-hash-hammer.raucb"
}
echo source > "$T/hash-hammer-0.4.0-source.tar.xz"; echo source > "$T/other.tar.xz"
release() { bash "$P/scripts/make-release.sh" "$1" 0000000 ${2:-} > "$T/out" 2>&1; }
src=$T/hash-hammer-0.4.0-source.tar.xz

project 0.4.0 "$T/owner.pem"
check "a release" 'release 0.4.0 "$src" && [ -f "$P/release-0.4.0/$(basename "$src")" ] && (cd "$P/release-0.4.0" && sha256sum --quiet -c SHA256SUMS)'
project 0.4.0 "$T/owner.pem"
check "another version than the image" '! release 0.4.1 "$src" && [ ! -e "$P/release-0.4.1" ]'
for a in dev both; do
    project 0.4.0 "$T/$a.pem"
    check "a release for owners never trusts the development key ($a)" \
        '! release 0.4.0 "$src" && grep -q "development" "$T/out" && [ ! -e "$P/release-0.4.0" ]'
done
project 0.4.0-rc.5 "$T/dev.pem"
check "a test version may, and says so" 'release 0.4.0-rc.5 && grep -q "NOTE.*development" "$T/out"'
project 0.4.0 "$T/owner.pem"; touch "$P/build/hash-hammer/conf/dev-bundle.conf"
check "a release for owners has the signed programs" '! release 0.4.0 "$src" && grep -q "dev-bundle.conf" "$T/out"'
project 0.4.0 "$T/owner.pem"
check "a release for owners needs the source" '! release 0.4.0 && grep -q "source" "$T/out" && [ ! -e "$P/release-0.4.0" ]'
check "and the right file" '! release 0.4.0 "$T/other.tar.xz" && [ ! -e "$P/release-0.4.0" ]'

[ "$fails" = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }

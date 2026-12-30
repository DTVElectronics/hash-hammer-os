#!/usr/bin/env bash
# Pack a DEVELOPMENT version of the Hash Hammer programs for an image:
#
#   scripts/make-dev-bundle.sh <hash-hammer checkout>
#
# It takes what `scripts/dev-deploy.sh --build-only all` of that checkout built last
# (~/.cache/hash-hammer-dev/out), builds the update watchdog, adds the units, scripts, settings and the owner
# guide of the same commit, and signs the result with a key of this PC in dev-keys/.
# The build uses it from then on, with a warning: such an image must not be given to
# an owner. Back to the release: delete build/hash-hammer/conf/dev-bundle.conf.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
src=$(cd "${1:?usage: make-dev-bundle.sh <hash-hammer checkout>}" && pwd)
out=${HH_DEV_CACHE:-$HOME/.cache/hash-hammer-dev}/out
conf=$here/build/hash-hammer/conf
dl=$here/downloads/hash-hammer-bundle
target=aarch64-unknown-linux-gnu

die() { echo "make-dev-bundle.sh: $*" >&2; exit 1; }
[ -z "$(git -C "$src" status --porcelain)" ] || die "$src has changes that are not committed"
version=$(git -C "$src" describe); version=${version#v}-dev

tmp=$(mktemp -d /var/tmp/hh-dev-bundle.XXXXXX)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/out" "$tmp/src"
# A copy under the lock of dev-deploy.sh: other checkouts build into the same folder.
( flock 8; cp -r "$out/." "$tmp/out/" ) 8>"$out/../lock"
for p in daemon display ui; do
    [ "$(cat "$tmp/out/$p.version")" = "$version" ] \
        || die "$p was built as $(cat "$tmp/out/$p.version"), not $version. First run: $src/scripts/dev-deploy.sh --build-only all"
done

# The commit as it is, with the programs where package.sh looks for them.
git -C "$src" archive HEAD | tar -x -C "$tmp/src"
bin=$tmp/src/target/$target/release
mkdir -p "$bin" "$tmp/web"
cp "$tmp/out/hash-hammer" "$tmp/out/hash-hammer-display" "$bin/"
cp "$tmp/out/hash-hammer-ui" "$tmp/web/server"
cp -r "$tmp/out/public" "$tmp/web/public"
# The development build never deletes the files of older builds (12 MB each time).
# Keep what the page or the server program names, and what those files name.
(
    cd "$tmp/web/public/assets"
    ls -p | grep -v / | grep -- '-dxh' > "$tmp/all"
    cat ../index.html "$tmp/web/server" | LC_ALL=C grep -aoFf "$tmp/all" | sort -u > "$tmp/keep"
    while :; do
        n=$(wc -l < "$tmp/keep")
        { cat "$tmp/keep"; xargs cat < "$tmp/keep" | LC_ALL=C grep -aoFf "$tmp/all"; } | sort -u > "$tmp/keep2"
        mv "$tmp/keep2" "$tmp/keep"
        [ "$(wc -l < "$tmp/keep")" != "$n" ] || break
    done
    grep -q '\.wasm$' "$tmp/keep" || die "no web program (.wasm) found in the page"
    { grep -vxFf "$tmp/keep" "$tmp/all" || true; } | xargs -r rm --
    echo "web files: $(wc -l < "$tmp/keep") of $(wc -l < "$tmp/all") are in use"
)
# dev-deploy does not build the update watchdog: do it here, in its container, from its
# copy of the source, with its settings.
cache=$out/..
image=localhost/hash-hammer-dev-base:$(sed -n '/^FROM .* AS base/,/^FROM /p' "$src/Dockerfile" | sed '$d' | sha256sum | cut -c1-12)
(
    flock 8
    [ "$(cat "$cache/src/.hh_version")" = "$version" ] || die "another checkout was built meanwhile. Run dev-deploy.sh and this again"
    podman run --rm --security-opt label=disable -e HASH_HAMMER_VERSION="$version" \
        -v "$cache/src:/work" -v "$cache/target:/cache/target" \
        -v "$cache/registry:/root/.cargo/registry" -v "$cache/git:/root/.cargo/git" -v "$bin:/bin-out" \
        -w /work "$image" bash -ec '
            export PKG_CONFIG_PATH=/usr/lib/aarch64-linux-gnu/pkgconfig:/usr/share/pkgconfig
            export PKG_CONFIG_ALLOW_CROSS=1 PKG_CONFIG_SYSROOT_DIR=/ CARGO_TARGET_DIR=/cache/target RUSTUP_AUTO_INSTALL=0
            export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=/usr/bin/aarch64-linux-gnu-gcc
            pinned=$(sed -n "s/^channel *= *\"\(.*\)\"/\1/p" rust-toolchain.toml)
            case "$(rustup toolchain list)" in "$pinned"-*) export RUSTUP_TOOLCHAIN="$pinned" ;; esac
            cargo build --locked --profile dev-deploy --target aarch64-unknown-linux-gnu \
                -p hash-hammer -p hash-hammer-display -p hash-hammer-rollback --bin hash-hammer-rollback
            install -m755 /cache/target/aarch64-unknown-linux-gnu/dev-deploy/hash-hammer-rollback /bin-out/'
) 8>"$cache/lock"
(cd "$tmp/src" && uvx --from "zensical==0.0.74" zensical build --strict)

HASH_HAMMER_VERSION=$version SOURCE_DATE_EPOCH=$(git -C "$src" log -1 --format=%ct) DX_WEB_DIR=$tmp/web \
    bash "$tmp/src/scripts/package.sh" "$target" "$tmp/dist"
bundle=hash-hammer-bundle-$version-$target.tar.gz

key=$here/dev-keys/dev-bundle.key.pem
if [ ! -f "$key" ]; then
    mkdir -p "$here/dev-keys"
    (umask 077; openssl genpkey -algorithm ED25519 -out "$key")
fi
bash "$tmp/src/scripts/sign-bundle.sh" "$tmp/dist/$bundle" "$key"
# The raw 32 bytes in base64, like vendor-release.pub.
openssl pkey -in "$key" -pubout -outform DER | tail -c 32 | base64 > "$dl/dev-bundle.pub"
cp "$tmp/dist/$bundle" "$tmp/dist/$bundle.sha256" "$dl/"

mkdir -p "$conf"
cat > "$conf/dev-bundle.conf" <<END
# Written by scripts/make-dev-bundle.sh: development programs, not for owners.
HH_BUNDLE_VERSION = "$version"
HH_BUNDLE_SHA256 = "$(sha256sum "$dl/$bundle" | cut -d' ' -f1)"
HH_BUNDLE_KEY = "dev-bundle.pub"
END
grep -qs '^include conf/dev-bundle.conf' "$conf/auto.conf" || echo 'include conf/dev-bundle.conf' >> "$conf/auto.conf"
echo "the next build uses $dl/$bundle"

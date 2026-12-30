#!/usr/bin/env bash
# Fetch the upstream Yocto layers for hash-hammer-os at exact commits.
#
# Base: Yocto 6.0 "wrynose" (LTS, maintained until April 2030).
#
# Every layer is pinned to one commit, so the same checkout of this repo
# always builds the same OS. To update: change a pin below, run this script,
# do a full build, test the image on a board, then commit the new pin.
#
# Usage: layers/clone-all.sh            fetch / move every layer to its pin
#        layers/clone-all.sh --check    only report layers that are off-pin
#
# Safe to run again: a layer already at its pin is left alone, and a layer
# with local changes is never touched (the script stops instead).
set -euo pipefail
cd "$(dirname "$0")"

# name                url                                               commit
LAYERS="
bitbake              https://git.openembedded.org/bitbake               6e260eb6ab1631607ea414d9ff8ede1155faa5d9
openembedded-core    https://git.openembedded.org/openembedded-core     85c7220a16f59fa95e741509a02da084691b2e51
meta-openembedded    https://git.openembedded.org/meta-openembedded     bb4179b4cd0fb7ad7774db3c3cf3e1faac2ce915
meta-arm             https://git.yoctoproject.org/meta-arm              673e8d7c5dcd14de58092eb73e6ecc5eee5c1735
meta-rockchip        https://git.yoctoproject.org/meta-rockchip         9d02575bfd9ca5e87c394f593f2bbdbdee914d4e
meta-rauc            https://github.com/rauc/meta-rauc                  38da0e5866a953e664001ba90b5edad68d68cd5d
meta-webkit          https://github.com/Igalia/meta-webkit              1475475a130f43150042312fff8a98f0a8c263cb
"
# bitbake            tag yocto-6.0.5 (branch 2.18)
# openembedded-core  wrynose, 2026-12-19: yocto-6.0.5 plus later CVE fixes
# meta-rauc          wrynose, RAUC 1.15.2 (the system updater)
# meta-webkit        wrynose-latest, 2026-12-15 (the browser for a monitor on HDMI)
# the others         wrynose branch heads as of 2026-12-27

check_only=0
[ "${1:-}" = "--check" ] && check_only=1
off=0

while read -r name url commit; do
    [ -n "$name" ] || continue
    if [ ! -e "$name/.git" ]; then
        if [ "$check_only" = 1 ]; then echo "MISSING $name"; off=1; continue; fi
        echo "FETCH   $name $commit"
        git init -q "$name"
        git -C "$name" remote add origin "$url"
    fi
    if [ "$(git -C "$name" rev-parse -q --verify HEAD 2>/dev/null || true)" = "$commit" ]; then
        # The bitbake symlink that ./setup creates in openembedded-core is ours.
        dirty=$(git -C "$name" status --porcelain | grep -v '^?? bitbake$' || true)
        if [ -n "$dirty" ]; then echo "CHANGED $name (local changes)"; off=1; else echo "OK      $name $commit"; fi
        continue
    fi
    if [ "$check_only" = 1 ]; then echo "OFF-PIN $name"; off=1; continue; fi
    if git -C "$name" rev-parse -q --verify HEAD >/dev/null 2>&1 \
        && ! git -C "$name" diff-index --quiet HEAD --; then
        echo "ERROR: layers/$name has local changes; commit or remove them first" >&2
        exit 1
    fi
    [ "$(git -C "$name" remote get-url origin)" = "$url" ] || git -C "$name" remote set-url origin "$url"
    git -C "$name" fetch -q --depth 1 origin "$commit"
    git -C "$name" checkout -q --detach "$commit"
    echo "PINNED  $name $commit"
done <<EOF
$LAYERS
EOF

exit "$off"

#!/usr/bin/env bash
set -uo pipefail
log() { echo "[$(date +%H:%M:%S)] $*"; }
clone() {
  local url="$1" dir="$2" br="$3"
  if [ -d "$dir/.git" ]; then log "SKIP $dir (exists)"; return 0; fi
  log "CLONE $dir ($br)"
  git clone --depth 1 --branch "$br" "$url" "$dir" \
    && log "DONE $dir" || log "FAIL $dir"
}
clone https://git.openembedded.org/bitbake            bitbake            2.8        &
clone https://git.openembedded.org/openembedded-core  openembedded-core  scarthgap  &
clone https://git.openembedded.org/meta-openembedded  meta-openembedded  scarthgap  &
clone https://git.yoctoproject.org/meta-arm           meta-arm           scarthgap  &
clone https://git.yoctoproject.org/meta-virtualization meta-virtualization scarthgap &
clone https://github.com/radxa/meta-rockchip          meta-rockchip      scarthgap  &
wait
log "ALL CLONES FINISHED"

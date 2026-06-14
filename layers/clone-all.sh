#!/usr/bin/env bash
# Fetch the upstream Yocto layers for hash-hammer-os.
#
# Target Yocto release: wrynose (oe-core master, the active development series),
# chosen to get the newest rustc for building the hash-hammer Rust + Dioxus
# stack. The Radxa Zero 3E BSP (radxa/meta-rockchip) is only published for
# scarthgap, so we clone its scarthgap branch and PORT it onto wrynose
# (LAYERSERIES_COMPAT bump below, plus recipe fixes carried in meta-hash-hammer).
set -uo pipefail
cd "$(dirname "$0")"
log() { echo "[$(date +%H:%M:%S)] $*"; }

clone() {
  local url="$1" dir="$2" br="$3"
  rm -rf "$dir"
  log "CLONE $dir ($br)"
  git clone --depth 1 --branch "$br" "$url" "$dir" >/dev/null 2>&1 \
    && log "DONE $dir" || log "FAIL $dir"
}

clone https://git.openembedded.org/bitbake             bitbake             master &
clone https://git.openembedded.org/openembedded-core   openembedded-core   master &
clone https://git.openembedded.org/meta-openembedded   meta-openembedded   master &
clone https://git.yoctoproject.org/meta-arm            meta-arm            master &
clone https://git.yoctoproject.org/meta-virtualization meta-virtualization master &
clone https://github.com/radxa/meta-rockchip           meta-rockchip       scarthgap &
wait

# --- Port meta-rockchip (scarthgap) onto whinlatter ---
# Declare whinlatter compatibility so bitbake accepts the layer. Recipe-level
# fixes for the newer Yocto are carried in meta-hash-hammer (higher priority).
if [ -f meta-rockchip/conf/layer.conf ]; then
  sed -i 's/^\(LAYERSERIES_COMPAT_rockchip\s*=\s*\).*$/\1"scarthgap wrynose"/' \
    meta-rockchip/conf/layer.conf
  log "PORT meta-rockchip LAYERSERIES_COMPAT -> scarthgap wrynose"

  # oe-core master dropped the plain `mesa` recipe (only mesa-gl remains), so
  # meta-rockchip's mesa_%.bbappend dangles and parsing fails. It only adds
  # panfrost/kmsro GPU PACKAGECONFIG, irrelevant to a cmdline image — drop it.
  rm -f meta-rockchip/recipes-graphics/mesa/mesa_%.bbappend
  log "PORT removed dangling mesa_%.bbappend"

  # wrynose requires layer wic/wks files under files/wic (WKS_SEARCH_PATH +
  # sanity check). meta-rockchip keeps rockchip.wks in wic/ at the layer root.
  if [ -d meta-rockchip/wic ] && [ ! -d meta-rockchip/files/wic ]; then
    mkdir -p meta-rockchip/files
    mv meta-rockchip/wic meta-rockchip/files/wic
    log "PORT moved meta-rockchip/wic -> files/wic"
  fi

  # oe-core master sets a correct default S; recipes that still hardcode
  # S = "${WORKDIR}/git" now fail do_qa_unpack (the dir moved under sources/).
  # Drop those assignments so the default applies (rkbin recipes).
  find meta-rockchip -name '*.bb' -exec sed -i '/^S = "${WORKDIR}\/git"/d' {} +
  log "PORT removed hardcoded S = \${WORKDIR}/git assignments"
fi

log "ALL CLONES FINISHED"

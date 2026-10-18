# Licence compliance for Hash Hammer OS images (included by
# conf/distro/hash-hammer-os.conf; under nodistro add
# `require conf/distro/include/hash-hammer-license-compliance.inc` to local.conf).
#
# The image ships GPL-2.0 (kernel, U-Boot, busybox...), GPL-3.0 (hash-hammer
# itself) and LGPL components, so a release must be accompanied by the
# corresponding source and licence texts (GPLv3 s.6).

# Archive the original sources + patches + recipes of every copyleft recipe
# into tmp/deploy/sources/ (COPYLEFT_LICENSE_INCLUDE defaults to GPL*/LGPL*/
# AGPL*). Ship that tree, or a written offer for it, with each release.
INHERIT += "archiver"
ARCHIVER_MODE[src] = "original"
ARCHIVER_MODE[diff] = "1"
ARCHIVER_MODE[recipe] = "1"

# Put the licence manifest and every package's licence texts into the
# rootfs (/usr/share/common-licenses) so they ship with each unit.
COPY_LIC_MANIFEST = "1"
COPY_LIC_DIRS = "1"
LICENSE_CREATE_PACKAGE = "1"

# KNOWN GAPS (not solved by this file):
# - hash-hammer-daemons, hash-hammer-ui and influxdb3 let cargo/dx download
#   crates during do_compile (do_compile[network] = "1"), so the archiver
#   and create-spdx only see the top-level tarball/git tree, not the ~1000
#   crates (MIT/Apache/BSD/ISC/MPL-2.0/...). Fix by vendoring (crates://
#   SRC_URI via cargo-update-recipe-crates, or a cargo-vendor tarball per
#   release) and a third-party notice file (cargo-about).
# - rockchip-rkbin (TPL/BL31 blobs): check its redistribution terms before
#   shipping images.

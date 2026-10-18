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
# "original" already stores every SRC_URI entry (tarballs AND patches) as
# fetched. ARCHIVER_MODE[diff] is not used: its do_unpack_and_patch copies
# ${S} to ${S}.orig and fails on recipes with S = "${UNPACKDIR}" (oe-core's
# systemd-serialgetty and the layer's own config recipes), and it would only
# add a redundant combined diff.
ARCHIVER_MODE[src] = "original"
ARCHIVER_MODE[recipe] = "1"

# Put the licence manifest and every package's licence texts into the
# rootfs (/usr/share/common-licenses) so they ship with each unit.
COPY_LIC_MANIFEST = "1"
COPY_LIC_DIRS = "1"
LICENSE_CREATE_PACKAGE = "1"

# KNOWN GAPS (not solved by this file):
# - hash-hammer-bundle installs prebuilt binaries: the archiver stores the
#   bundle tarball, which is NOT the corresponding source. Ship the main
#   repo's source at the bundle's commit (its version string ends in
#   -g<commit>) plus its Cargo.lock crates with each release.
# - influxdb3 lets cargo download crates during do_compile (do_compile[network] = "1"), so the archiver
#   and create-spdx only see the top-level tarball/git tree, not the ~1000
#   crates (MIT/Apache/BSD/ISC/MPL-2.0/...). Fix by vendoring (crates://
#   SRC_URI via cargo-update-recipe-crates, or a cargo-vendor tarball per
#   release) and a third-party notice file (cargo-about).
# - rockchip-rkbin (TPL/BL31 blobs): check its redistribution terms before
#   shipping images.

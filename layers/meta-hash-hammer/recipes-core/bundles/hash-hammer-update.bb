SUMMARY = "Hash Hammer OS update file (.raucb)"
DESCRIPTION = "The whole system in one signed file, installed with \
hh-os-update install FILE on a running miner. The same bytes as on a new card."
LICENSE = "MIT"

inherit bundle

RAUC_BUNDLE_COMPATIBLE = "${HH_OS_COMPATIBLE}"
RAUC_BUNDLE_VERSION = "${DISTRO_VERSION}"
RAUC_BUNDLE_DESCRIPTION = "${DISTRO_NAME} ${DISTRO_VERSION}"
RAUC_BUNDLE_FORMAT = "verity"

HH_UPDATE_IMAGE ?= "hash-hammer-image"
RAUC_BUNDLE_SLOTS = "rootfs"
RAUC_SLOT_rootfs = "${HH_UPDATE_IMAGE}"
RAUC_SLOT_rootfs[fstype] = "ext4"
BUNDLE_ARGS += ' --mksquashfs-args="-comp zstd -Xcompression-level 19 -b 256k" '

# Made by scripts/make-dev-keys.sh. A release is signed with the owner's
# certificate instead (docs/os-update.md).
RAUC_KEY_FILE ?= "${HH_OS_KEYS}/dev-update.key.pem"
RAUC_CERT_FILE ?= "${HH_OS_KEYS}/dev-update.cert.pem"

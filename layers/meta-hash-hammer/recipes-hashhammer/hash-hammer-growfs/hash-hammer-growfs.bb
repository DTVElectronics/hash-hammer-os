SUMMARY = "Grow rootfs to fill the SD card on first boot"
DESCRIPTION = "One-shot systemd service that expands the root partition to the \
full size of the storage device and online-resizes the ext4 filesystem, so a \
single .wic uses the whole card (16 GB, 64 GB, etc.) for logs and InfluxDB data."
# Part of the GPL-licensed hash-hammer project; no licence file ships with
# these sources, so point at the common licence text.
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

SRC_URI = "file://hh-growroot file://hash-hammer-growfs.service"
S = "${UNPACKDIR}"

inherit systemd

SYSTEMD_SERVICE:${PN} = "hash-hammer-growfs.service"
SYSTEMD_AUTO_ENABLE = "enable"

# Tools the grow script uses at runtime.
RDEPENDS:${PN} = "util-linux-sfdisk util-linux-partx util-linux-findmnt \
    e2fsprogs-resize2fs e2fsprogs-tune2fs coreutils sed gawk"

do_install() {
    install -d ${D}${sbindir}
    install -m 0755 ${S}/hh-growroot ${D}${sbindir}/hh-growroot
    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${S}/hash-hammer-growfs.service ${D}${systemd_system_unitdir}/
}

SUMMARY = "Hash Hammer OS: two systems on the card, one data partition"
DESCRIPTION = "The first program after the kernel (partitions, data, overlays), \
the check that keeps or gives up a new system, and hh-os-update. The boot loader \
side is recipes-bsp/u-boot, the updater itself is RAUC."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

SRC_URI = " \
    file://hh-preinit \
    file://hh-os-lib.sh \
    file://hh-os-confirm \
    file://hh-os-pre-install \
    file://hh-os-update \
    file://hh-factory-reset \
    file://hash-hammer-os-confirm.service \
    file://hh-panel-turn \
    file://hash-hammer-panel-turn.service \
    file://hash-hammer-panel-turn.path \
    file://no-data.conf \
"
S = "${UNPACKDIR}"

inherit systemd
PACKAGE_ARCH = "${MACHINE_ARCH}"

SYSTEMD_SERVICE:${PN} = "hash-hammer-os-confirm.service hash-hammer-panel-turn.service hash-hammer-panel-turn.path"
SYSTEMD_AUTO_ENABLE = "enable"

RDEPENDS:${PN} = "rauc u-boot-fw-utils u-boot-env curl coreutils sed grep gawk findutils \
    util-linux-flock util-linux-sfdisk util-linux-partx util-linux-mount util-linux-umount util-linux-mountpoint \
    e2fsprogs-mke2fs e2fsprogs-e2fsck e2fsprogs-tune2fs e2fsprogs-dumpe2fs"

do_install() {
    install -D -m 0755 ${S}/hh-preinit ${D}${sbindir}/hh-preinit
    install -m 0755 ${S}/hh-os-update ${S}/hh-factory-reset ${D}${sbindir}/
    install -d ${D}${libexecdir}/hash-hammer-os
    install -m 0644 ${S}/hh-os-lib.sh ${D}${libexecdir}/hash-hammer-os/
    install -m 0755 ${S}/hh-os-confirm ${S}/hh-os-pre-install ${S}/hh-panel-turn ${D}${libexecdir}/hash-hammer-os/
    install -D -m 0644 ${S}/hash-hammer-os-confirm.service \
        ${D}${systemd_system_unitdir}/hash-hammer-os-confirm.service
    install -m 0644 ${S}/hash-hammer-panel-turn.service ${S}/hash-hammer-panel-turn.path \
        ${D}${systemd_system_unitdir}/
    for u in hash-hammer influxdb3-core; do
        install -D -m 0644 ${S}/no-data.conf ${D}${systemd_system_unitdir}/$u.service.d/20-no-data.conf
    done

    # What the boot loader needs to know about this system.
    install -d ${D}/boot
    printf 'hh_args=%s\nhh_fdt=%s\n' "${HH_KERNEL_ARGS}" "${NONFITDT}" > ${D}/boot/hh-boot.env

    # Folders that hh-preinit mounts something on; the system is read-only.
    install -d ${D}/data ${D}/configs
}
FILES:${PN} += "/boot/hh-boot.env /data /configs ${systemd_system_unitdir}"

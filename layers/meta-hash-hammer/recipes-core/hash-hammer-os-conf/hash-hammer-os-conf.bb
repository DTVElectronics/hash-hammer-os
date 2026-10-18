SUMMARY = "Hash Hammer OS-level systemd configuration"
DESCRIPTION = "Board/OS policy for the Hash Hammer image that is not part of \
the miner application: panel VT free of gettys, hardware watchdog, capped \
persistent journal, no LLMNR, bounded wait for time sync, and the end1 \
Ethernet name the daemon expects."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

SRC_URI = " \
    file://system-watchdog.conf \
    file://journald.conf \
    file://resolved.conf \
    file://10-hash-hammer-end1.link \
    file://time-wait-sync-timeout.conf \
    file://10-hash-hammer-os.preset \
"
S = "${UNPACKDIR}"

inherit allarch

do_install() {
    # tty1 is the panel framebuffer's VT. getty@tty1 (Type=idle) starts a few
    # seconds into boot, vhangup()s tty1 (SIGHUP to hash-hammer-display),
    # resets it to text mode and draws a login prompt over the panel. Mask it
    # (and logind's autovt alias for the same VT), as stage2.sh does on the
    # Radxa BSP image. The serial console getty is unaffected.
    install -d ${D}${sysconfdir}/systemd/system
    ln -sf /dev/null ${D}${sysconfdir}/systemd/system/getty@tty1.service
    ln -sf /dev/null ${D}${sysconfdir}/systemd/system/autovt@tty1.service
    # ...and keep the image's offline preset-all from trying to enable the
    # masked getty@tty1 (it fails the rootfs otherwise).
    install -D -m 0644 ${S}/10-hash-hammer-os.preset \
        ${D}${systemd_unitdir}/system-preset/10-hash-hammer-os.preset

    install -D -m 0644 ${S}/system-watchdog.conf \
        ${D}${systemd_unitdir}/system.conf.d/10-hash-hammer-os.conf
    install -D -m 0644 ${S}/journald.conf \
        ${D}${systemd_unitdir}/journald.conf.d/10-hash-hammer-os.conf
    install -D -m 0644 ${S}/resolved.conf \
        ${D}${systemd_unitdir}/resolved.conf.d/10-hash-hammer-os.conf
    install -D -m 0644 ${S}/10-hash-hammer-end1.link \
        ${D}${systemd_unitdir}/network/10-hash-hammer-end1.link
    install -D -m 0644 ${S}/time-wait-sync-timeout.conf \
        ${D}${systemd_system_unitdir}/systemd-time-wait-sync.service.d/10-hash-hammer-os.conf
}

FILES:${PN} = " \
    ${sysconfdir}/systemd/system \
    ${systemd_unitdir}/system.conf.d \
    ${systemd_unitdir}/system-preset \
    ${systemd_unitdir}/journald.conf.d \
    ${systemd_unitdir}/resolved.conf.d \
    ${systemd_unitdir}/network \
    ${systemd_system_unitdir}/systemd-time-wait-sync.service.d \
"

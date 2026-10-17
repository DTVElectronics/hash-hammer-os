SUMMARY = "Hash Hammer OS-level systemd configuration"
DESCRIPTION = "Board/OS policy for the Hash Hammer image that is not part of \
the miner application: keeps the front-panel VT (tty1) free for \
hash-hammer-display."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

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
}

FILES:${PN} = "${sysconfdir}/systemd/system"

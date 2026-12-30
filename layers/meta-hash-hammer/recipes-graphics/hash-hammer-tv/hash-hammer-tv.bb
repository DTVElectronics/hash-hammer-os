SUMMARY = "Hash Hammer OS: the dashboard on a monitor at HDMI"
DESCRIPTION = "Starts a full-screen browser (WPE WebKit with cog, straight on the \
screen, no desktop) with the page /tv of the miner's own web page while a monitor is \
connected. See docs/hdmi.md."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

SRC_URI = " \
    file://hh-tv \
    file://hh-tv-check \
    file://hash-hammer-tv.service \
    file://hash-hammer-tv-check.service \
    file://71-hash-hammer-tv.rules \
"
S = "${UNPACKDIR}"

# Its dependencies are built for the board.
PACKAGE_ARCH = "${TUNE_PKGARCH}"
inherit systemd

# Enabled: only the check. It starts the browser when there is a monitor.
SYSTEMD_SERVICE:${PN} = "hash-hammer-tv-check.service"
SYSTEMD_AUTO_ENABLE = "enable"

RDEPENDS:${PN} = "cog curl coreutils grep ttf-dejavu-sans hash-hammer-bundle"

do_install() {
    install -D -m 0755 ${S}/hh-tv ${D}${libexecdir}/hash-hammer-os/hh-tv
    install -m 0755 ${S}/hh-tv-check ${D}${libexecdir}/hash-hammer-os/hh-tv-check
    install -D -m 0644 ${S}/hash-hammer-tv.service ${D}${systemd_system_unitdir}/hash-hammer-tv.service
    install -m 0644 ${S}/hash-hammer-tv-check.service ${D}${systemd_system_unitdir}/hash-hammer-tv-check.service
    install -D -m 0644 ${S}/71-hash-hammer-tv.rules ${D}${nonarch_base_libdir}/udev/rules.d/71-hash-hammer-tv.rules
}
FILES:${PN} += "${systemd_system_unitdir} ${nonarch_base_libdir}/udev/rules.d"

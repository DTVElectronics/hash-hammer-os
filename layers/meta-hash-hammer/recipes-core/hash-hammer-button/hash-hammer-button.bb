SUMMARY = "Hash Hammer OS: the button on the case"
DESCRIPTION = "Hold the button on header pin 13 for 5 seconds to restart the miner, \
for 20 seconds to erase everything on it (hh-factory-reset in hash-hammer-ab)."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

SRC_URI = " \
    file://hh-button.c \
    file://hh-button-action \
    file://hash-hammer-button.service \
    file://70-hash-hammer-button.rules \
"
S = "${UNPACKDIR}"

RDEPENDS:${PN} = "hash-hammer-ab"

do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} -Wall -Wextra -Werror -o hh-button ${S}/hh-button.c
}

do_install() {
    install -D -m 0755 hh-button ${D}${libexecdir}/hash-hammer-os/hh-button
    install -m 0755 ${S}/hh-button-action ${D}${libexecdir}/hash-hammer-os/
    install -D -m 0644 ${S}/hash-hammer-button.service \
        ${D}${systemd_system_unitdir}/hash-hammer-button.service
    install -D -m 0644 ${S}/70-hash-hammer-button.rules \
        ${D}${nonarch_base_libdir}/udev/rules.d/70-hash-hammer-button.rules
}
FILES:${PN} += "${systemd_system_unitdir} ${nonarch_base_libdir}/udev/rules.d"

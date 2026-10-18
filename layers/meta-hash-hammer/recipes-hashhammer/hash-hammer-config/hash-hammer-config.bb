SUMMARY = "Hash Hammer OS (Yocto) adjustments to the bundle's systemd units"
DESCRIPTION = "Yocto-only systemd drop-ins for the units shipped by \
hash-hammer-bundle. The units, udev rule and default configs themselves come \
from the signed release bundle (one source of truth), never from copies here."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

# files/dropins/<unit>.d/*.conf -> ${systemd_system_unitdir}/<unit>.d/
# (50-time-sync.conf: start mining only once the clock is synchronised).
SRC_URI = "file://dropins"
S = "${UNPACKDIR}"

inherit allarch

RDEPENDS:${PN} += "hash-hammer-bundle"

do_install() {
    for d in ${S}/dropins/*.d; do
        install -d ${D}${systemd_system_unitdir}/$(basename $d)
        install -m 0644 $d/*.conf ${D}${systemd_system_unitdir}/$(basename $d)/
    done
}

FILES:${PN} += "${systemd_system_unitdir}"

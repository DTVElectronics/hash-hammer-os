SUMMARY = "Hash Hammer systemd units, udev rules and default configs"
DESCRIPTION = "Installs the hash-hammer.target service set (miner, display, UI, \
influxdb3, rollback), the DRM udev rule, default /etc/hash-hammer configs and \
the /var/lib/hash-hammer data dirs, and enables the service set."
# Part of the GPL-licensed hash-hammer project; no licence file ships with
# these sources, so point at the common licence text.
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

# files/systemd, files/udev and files/configs are verbatim copies of the main
# hash-hammer repo (see files/UPSTREAM; refresh with
# scripts/sync-from-main-repo.sh). Yocto-specific changes go in files/dropins/
# as systemd drop-ins, never into the copies.
#
# No InfluxDB admin token is shipped: a static token in the image would be
# the same secret on every unit. hash-hammer-firstboot mints a per-device
# token (mode 0600) before influxdb3-core.service first starts.
SRC_URI = "file://systemd file://configs file://udev file://dropins"
S = "${UNPACKDIR}"

inherit systemd

SYSTEMD_SERVICE:${PN} = "hash-hammer.target hash-hammer.service \
    hash-hammer-display.service hash-hammer-ui.service influxdb3-core.service"
SYSTEMD_AUTO_ENABLE = "enable"

# influxdb3-core.service's ExecStartPre uses bash; the display unit's
# ExecStartPre wait loop uses seq; the power-off guard drop-in uses grep.
RDEPENDS:${PN} += "bash coreutils grep"

do_install() {
    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${S}/systemd/*.service ${S}/systemd/*.target ${S}/systemd/*.timer \
        ${D}${systemd_system_unitdir}/

    for d in ${S}/dropins/*.d; do
        install -d ${D}${systemd_system_unitdir}/$(basename $d)
        install -m 0644 $d/*.conf ${D}${systemd_system_unitdir}/$(basename $d)/
    done

    install -d ${D}${sysconfdir}/hash-hammer
    install -m 0644 ${S}/configs/*.json ${D}${sysconfdir}/hash-hammer/

    install -d ${D}${sysconfdir}/udev/rules.d
    install -m 0644 ${S}/udev/*.rules ${D}${sysconfdir}/udev/rules.d/

    install -d ${D}/var/lib/hash-hammer/influxdb
    install -d ${D}/var/lib/hash-hammer/update-pending
    install -d ${D}/var/lib/hash-hammer/updates
}

# Ship all installed units (incl. the templated rollback@ units, which are
# instantiated on demand rather than enabled at boot).
FILES:${PN} += "${systemd_system_unitdir} ${sysconfdir}/hash-hammer \
    ${sysconfdir}/udev/rules.d /var/lib/hash-hammer"
CONFFILES:${PN} += "${sysconfdir}/hash-hammer/hh_config.json \
    ${sysconfdir}/hash-hammer/chains.json ${sysconfdir}/hash-hammer/pools.json"

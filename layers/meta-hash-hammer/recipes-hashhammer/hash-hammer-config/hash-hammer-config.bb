SUMMARY = "Hash Hammer systemd units, udev rules and default configs"
DESCRIPTION = "Installs the hash-hammer.target service set (miner, display, UI, \
influxdb3, rollback), the DRM udev rule, default /etc/hash-hammer configs and \
the /var/lib/hash-hammer data dirs, and enables the service set."
LICENSE = "CLOSED"

SRC_URI = "file://systemd file://configs file://udev"
S = "${UNPACKDIR}"

inherit systemd

SYSTEMD_SERVICE:${PN} = "hash-hammer.target hash-hammer.service \
    hash-hammer-display.service hash-hammer-ui.service influxdb3-core.service"
SYSTEMD_AUTO_ENABLE = "enable"

# influxdb3-core.service's ExecStartPre uses bash; the daemons run under systemd.
RDEPENDS:${PN} += "bash"

do_install() {
    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${S}/systemd/*.service ${S}/systemd/*.target ${S}/systemd/*.timer \
        ${D}${systemd_system_unitdir}/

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
    ${sysconfdir}/hash-hammer/chains.json ${sysconfdir}/hash-hammer/pools.json \
    ${sysconfdir}/hash-hammer/hh-admin-token.json"

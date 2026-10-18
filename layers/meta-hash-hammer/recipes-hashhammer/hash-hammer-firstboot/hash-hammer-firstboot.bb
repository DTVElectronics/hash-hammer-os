SUMMARY = "Hash Hammer first-boot provisioning"
DESCRIPTION = "One-shot services that give each unit its own identity and \
secrets on first boot: a per-device InfluxDB admin token (0600), miner_uuid \
derived from machine-id, miner_name and hostname hh-<6 hex>, and the 30-day \
InfluxDB retention once the database is up. Port of the provisioning steps \
of the main repo's scripts/stage2.sh."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

SRC_URI = " \
    file://hh-provision.sh \
    file://hh-firstboot \
    file://hh-influx-retention \
    file://hash-hammer-firstboot.service \
    file://hash-hammer-influx-retention.service \
"
S = "${UNPACKDIR}"

inherit allarch systemd

SYSTEMD_SERVICE:${PN} = "hash-hammer-firstboot.service hash-hammer-influx-retention.service"
SYSTEMD_AUTO_ENABLE = "enable"

# coreutils: base64, head -c, mktemp, sha256sum, od; systemd: systemd-id128.
RDEPENDS:${PN} = "coreutils sed grep systemd hash-hammer-config influxdb3"

do_install() {
    install -d ${D}${libexecdir}/hash-hammer
    install -m 0644 ${S}/hh-provision.sh ${D}${libexecdir}/hash-hammer/
    install -m 0755 ${S}/hh-firstboot ${S}/hh-influx-retention ${D}${libexecdir}/hash-hammer/
    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${S}/hash-hammer-firstboot.service \
        ${S}/hash-hammer-influx-retention.service ${D}${systemd_system_unitdir}/
}

FILES:${PN} += "${libexecdir}/hash-hammer"

SUMMARY = "Hash Hammer OS SSH access: key-only, admin user, key import"
DESCRIPTION = "Owner decision 2026-10-18: SSH key-only, never password. \
Creates the admin user hhadmin (no password, passwordless sudo), an sshd \
drop-in (no passwords, no root login, only hhadmin, no X11 forwarding) and \
a boot-time oneshot that installs authorized_keys from the FAT HHSETUP \
partition of the boot card and then deletes it there. Also writes the \
status file for the owner to HHSETUP."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

SRC_URI = " \
    file://hh-ssh-keys \
    file://hh-setup-drive.sh \
    file://hh-setup-status \
    file://hash-hammer-ssh-keys.service \
    file://hash-hammer-setup-status.service \
    file://hash-hammer-setup-status.timer \
    file://sshd-hash-hammer.conf \
    file://hhadmin.sudoers \
"
S = "${UNPACKDIR}"

inherit allarch useradd systemd

# '*' = no valid password, but NOT locked: OpenSSH (built without PAM here)
# refuses even key logins to accounts whose password field starts with '!'.
USERADD_PACKAGES = "${PN}"
USERADD_PARAM:${PN} = "--system --create-home --home-dir /home/hhadmin \
    --shell /bin/sh --user-group --password '*' hhadmin"

SYSTEMD_SERVICE:${PN} = "hash-hammer-ssh-keys.service hash-hammer-setup-status.timer"
SYSTEMD_AUTO_ENABLE = "enable"

# sudo for the admin; openssh-keygen prints the installed key fingerprints;
# util-linux findmnt/lsblk/mount find and mount HHSETUP; coreutils shred.
RDEPENDS:${PN} = "openssh-sshd openssh-keygen sudo coreutils grep sed \
    util-linux-findmnt util-linux-lsblk util-linux-mount util-linux-umount curl iproute2-ip"

do_install() {
    install -D -m 0755 ${S}/hh-ssh-keys ${D}${libexecdir}/hash-hammer/hh-ssh-keys
    install -m 0755 ${S}/hh-setup-status ${D}${libexecdir}/hash-hammer/hh-setup-status
    install -m 0644 ${S}/hh-setup-drive.sh ${D}${libexecdir}/hash-hammer/hh-setup-drive.sh
    install -d ${D}${systemd_system_unitdir}
    for u in hash-hammer-ssh-keys.service hash-hammer-setup-status.service hash-hammer-setup-status.timer; do
        install -m 0644 ${S}/$u ${D}${systemd_system_unitdir}/$u
    done
    install -D -m 0644 ${S}/sshd-hash-hammer.conf \
        ${D}${sysconfdir}/ssh/sshd_config.d/50-hash-hammer.conf
    install -D -m 0440 ${S}/hhadmin.sudoers ${D}${sysconfdir}/sudoers.d/50-hhadmin
}

FILES:${PN} = "${libexecdir}/hash-hammer ${systemd_system_unitdir} \
    ${sysconfdir}/ssh/sshd_config.d ${sysconfdir}/sudoers.d"

# For the workbench only: the normal image plus a root shell on the serial
# console, to look at a board that has no network. NEVER give it to an owner:
# whoever has a serial cable is root. SSH is as strict as in the normal image.
#
#   ./build.sh hash-hammer-image-bringup
#
# Serial console: pins 8/10 of the Radxa Zero 3E, 1,500,000 baud, 3.3 V.
require hash-hammer-image.bb

SUMMARY = "Hash Hammer OS for the workbench: root shell on the serial console"

IMAGE_FEATURES += "empty-root-password serial-autologin-root"
IMAGE_INSTALL:append = " strace util-linux-lsblk util-linux-dmesg usbutils"

hh_bringup_banner() {
    echo 'WORKBENCH IMAGE: root shell on the serial console. Do not ship.' \
        | tee -a ${IMAGE_ROOTFS}${sysconfdir}/issue ${IMAGE_ROOTFS}${sysconfdir}/motd > /dev/null
}
ROOTFS_POSTPROCESS_COMMAND += "hh_bringup_banner"

# What must not be lost or hidden on the workbench: emergency mode gives a shell
# instead of a restart, and the journal stays on the card.
hh_bringup_keep() {
    rm -f ${IMAGE_ROOTFS}${systemd_system_unitdir}/emergency.service.d/10-restart.conf \
        ${IMAGE_ROOTFS}${systemd_system_unitdir}/rescue.service.d/10-restart.conf
    install -d ${IMAGE_ROOTFS}${systemd_unitdir}/journald.conf.d
    printf '[Journal]\nStorage=persistent\nSystemMaxUse=200M\n' \
        > ${IMAGE_ROOTFS}${systemd_unitdir}/journald.conf.d/90-bringup.conf
}
ROOTFS_POSTPROCESS_COMMAND += "hh_bringup_keep"

SUMMARY = "Hash Hammer miner OS image (Radxa Zero 3E)"
DESCRIPTION = "The Hash Hammer mining stack (signed release bundle: miner, \
front-panel display, web UI, rollback watchdog; InfluxDB; first-boot \
provisioning) on a small systemd base with SSH and the tools needed to look \
after a miner."
LICENSE = "MIT"

inherit core-image

# Only what is named here (plus what it depends on) goes into the image.
# No package manager (there is no package feed: the OS is updated as a whole)
# and no boot splash program: the kernel shows our logo on the front panel until
# hash-hammer-display draws (recipes-kernel/linux/files/hash-hammer-logo.ppm).
IMAGE_FEATURES = ""

IMAGE_INSTALL = " \
    packagegroup-core-boot \
    hash-hammer-bundle \
    influxdb3 \
    hash-hammer-firstboot \
    hash-hammer-os-conf \
    hash-hammer-growfs \
    hash-hammer-ssh \
    ${HH_BASE_TOOLS} \
    ${HH_SUPPORT_TOOLS} \
"

# Kernel modules: Ethernet MAC and PHY, SPI, RTC and others are modules, and
# udev loads them by device tree. The whole set for now; trim to a named list
# once the board has been tested.
IMAGE_INSTALL:append = " kernel-modules"

# ca-certificates: TLS to pools and GitHub. tzdata: local time in logs and
# charts (the owner picks the time zone in the web UI).
IMAGE_INSTALL:append = " ca-certificates tzdata"

# The full versions of the tools our scripts and the miner software call
# (busybox lacks options they use), and the disk check for the root and
# HHSETUP partitions.
HH_BASE_TOOLS = " \
    bash coreutils findutils gawk grep sed gzip tar xz \
    util-linux procps iproute2 iputils-ping \
    e2fsprogs-e2fsck e2fsprogs-tune2fs util-linux-fsck dosfstools \
"

# For a person logged in over SSH who has to find a fault.
HH_SUPPORT_TOOLS = "less ethtool i2c-tools libgpiod-tools curl systemd-analyze"

# Programs that run as root for everybody (setuid). A miner has one login, and it
# uses sudo: take the right away from those that nothing here needs.
HH_NO_SETUID = "chfn chsh expiry gpasswd newgrp newuidmap newgidmap chage"
hh_drop_setuid() {
    for f in ${HH_NO_SETUID}; do
        for p in $(find ${IMAGE_ROOTFS}${bindir} ${IMAGE_ROOTFS}${sbindir} -name "$f" -o -name "$f.*"); do
            [ -L "$p" ] || chmod u-s,g-s "$p"
        done
    done
}
ROOTFS_POSTPROCESS_COMMAND += "hh_drop_setuid"

# Next to the plain image: a small file to download, with its checksum. Raspberry
# Pi Imager and balenaEtcher write it to a card as it is.
IMAGE_FSTYPES:append = " wic.xz wic.xz.sha256sum"

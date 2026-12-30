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
    hash-hammer-ab \
    hash-hammer-button \
    hash-hammer-ssh \
    hash-hammer-tv \
    tailscale \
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
# (busybox lacks options they use), and the disk check for the data and
# HHSETUP partitions.
HH_BASE_TOOLS = " \
    bash coreutils findutils gawk grep sed gzip tar xz \
    util-linux procps iproute2 iputils-ping \
    e2fsprogs-e2fsck e2fsprogs-tune2fs util-linux-fsck dosfstools \
"

# For a person logged in over SSH who has to find a fault.
# sftp-server: scp of today's OpenSSH (updates are copied with it).
HH_SUPPORT_TOOLS = "less ethtool i2c-tools libgpiod-tools curl systemd-analyze openssh-sftp-server"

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

# The system partition is 2 GB and read-only: no free space needed in it, and the
# build stops when it no longer fits.
IMAGE_OVERHEAD_FACTOR = "1.02"
IMAGE_ROOTFS_EXTRA_SPACE = "0"
IMAGE_ROOTFS_MAXSIZE = "2097152"
EXTRA_IMAGECMD:ext4 = "-i 8192 -m 0"

# The card image takes the finished ext4 image (hash-hammer.wks), but bitbake makes
# the short name only after all images are done.
hh_link_ext4() {
    f=$(ls -t ${IMGDEPLOYDIR}/${IMAGE_LINK_NAME}-*.ext4 | head -n 1)
    [ -n "$f" ] || bbfatal "no ext4 image of the system"
    ln -sf "$(basename "$f")" ${IMGDEPLOYDIR}/${IMAGE_LINK_NAME}.ext4
}
do_image_wic[prefuncs] += "hh_link_ext4"

# Every built system has its own name: hh-preinit notices a change by it.
hh_build_id() {
    sed -i '/^BUILD_ID=/d' ${IMAGE_ROOTFS}${nonarch_libdir}/os-release
    echo 'BUILD_ID="${DISTRO_VERSION}-${DATETIME}"' >> ${IMAGE_ROOTFS}${nonarch_libdir}/os-release
}
hh_build_id[vardepsexclude] += "DATETIME"
ROOTFS_POSTPROCESS_COMMAND += "hh_build_id"

# The numbers of the system users must be the same in every build: the data
# partition belongs to two systems, and a file keeps the number, not the name.
# When the build stops here, add or restore the user in useradd (a fixed --uid).
HH_USER_IDS = "systemd-network:994:991 systemd-timesync:995:992 systemd-resolve:996:993 \
    hhadmin:997:996 sshd:998:998 messagebus:999:999"
HH_GROUP_IDS = "empower:994 systemd-journal:995 render:997"
python hh_check_ids() {
    etc = d.expand("${IMAGE_ROOTFS}${sysconfdir}/")
    users, groups = {}, {}
    for l in open(etc + "passwd"):
        f = l.split(":")
        if 100 < int(f[2]) < 65534: users[f[0]] = "%s:%s" % (f[2], f[3])
    for l in open(etc + "group"):
        f = l.split(":")
        if 100 < int(f[2]) < 65534: groups[f[0]] = f[2]
    want = dict(x.split(":", 1) for x in d.getVar("HH_USER_IDS").split())
    wantg = dict(x.split(":") for x in d.getVar("HH_GROUP_IDS").split())
    wantg.update({u: i.split(":")[1] for u, i in want.items()})
    if users != want or groups != wantg:
        bb.fatal("System users changed: have %s %s, want %s %s (see hash-hammer-image.bb)" % (users, groups, want, wantg))
}
ROOTFS_POSTPROCESS_COMMAND += "hh_check_ids"

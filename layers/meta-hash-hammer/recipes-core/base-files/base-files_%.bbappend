# Root on an SD card: no write for every file that is read (noatime), and
# collect changes for 30 s instead of 5. Programs that need their data safe
# flush it themselves. The last field 1 lets the disk check run at start.
do_install:append:hash-hammer() {
    sed -i 's|^/dev/root .*|/dev/root            /                    ext4       noatime,commit=30     1  1|' ${D}${sysconfdir}/fstab
    grep -q '^/dev/root.*noatime' ${D}${sysconfdir}/fstab || bbfatal "fstab has no /dev/root line to change"
}

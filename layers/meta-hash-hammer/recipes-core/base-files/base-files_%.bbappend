# The system partition is never written (hh-preinit puts the owner's data over it),
# so nothing to check or to mount again.
do_install:append:hash-hammer() {
    sed -i 's|^/dev/root .*|/dev/root            /                    ext4       ro                    0  0|' ${D}${sysconfdir}/fstab
    grep -q '^/dev/root.* ro ' ${D}${sysconfdir}/fstab || bbfatal "fstab has no /dev/root line to change"
}

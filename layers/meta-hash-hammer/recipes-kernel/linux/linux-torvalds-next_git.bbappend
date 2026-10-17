# We build a much newer linux-next (6.16+) than meta-rockchip's original pin
# (6.11-rc6), because the old pin's commit was garbage-collected upstream
# (see SRCREV override in conf/machine/hash-hammer.conf).
#
# scarthgap's kern-tools-native ships an old kconfiglib that cannot parse the
# newer kernel's Kconfig grammar and crashes with:
#   arch/Kconfig:955: error: couldn't parse 'transitional': syntax error
#
# do_kernel_configcheck is an advisory audit (it reports config-fragment vs
# .config mismatches); it does NOT influence the kernel .config that
# do_configure already produced with the kernel's own in-tree Kconfig tools.
# Skip it so the build can proceed to compile/deploy.
do_kernel_configcheck[noexec] = "1"

FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

# Board device tree (uart4 / i2c4 / spi3 + ST7789V panel) and the config
# fragment the panel/thermal/PHY need. kernel-yocto merges *.cfg from SRC_URI
# into the defconfig; the .dts is copied into the tree in do_patch below.
SRC_URI:append:hash-hammer = " \
    file://rk3566-hash-hammer.dts \
    file://hash-hammer.cfg \
"

do_patch:append:hash-hammer() {
    dtsdir="${S}/arch/${ARCH}/boot/dts/rockchip"
    install -m 0644 "${UNPACKDIR}/rk3566-hash-hammer.dts" "$dtsdir/rk3566-hash-hammer.dts" || \
        bbfatal "could not install rk3566-hash-hammer.dts into the kernel tree"
    if ! grep -q 'rk3566-hash-hammer.dtb' "$dtsdir/Makefile"; then
        printf '%s\n' 'dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3566-hash-hammer.dtb' >> "$dtsdir/Makefile"
    fi
}

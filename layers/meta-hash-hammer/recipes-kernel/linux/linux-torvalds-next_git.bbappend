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

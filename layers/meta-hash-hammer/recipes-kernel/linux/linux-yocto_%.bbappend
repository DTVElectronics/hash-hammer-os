FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

# Board device tree (uart4 / i2c4 / spi3 + ST7789V panel) and the config
# fragment the miner needs. kernel-yocto merges *.cfg from SRC_URI into the
# defconfig; the .dts is copied into the tree in do_patch below.
SRC_URI:append:hash-hammer = " \
    file://rk3566-hash-hammer.dts \
    file://hash-hammer.cfg \
    file://hash-hammer-logo.ppm \
"

do_patch:append:hash-hammer() {
    dtsdir="${S}/arch/arm64/boot/dts/rockchip"
    install -m 0644 "${UNPACKDIR}/rk3566-hash-hammer.dts" "$dtsdir/rk3566-hash-hammer.dts" || \
        bbfatal "could not install rk3566-hash-hammer.dts into the kernel tree"
    if ! grep -q 'rk3566-hash-hammer.dtb' "$dtsdir/Makefile"; then
        printf '%s\n' 'dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3566-hash-hammer.dtb' >> "$dtsdir/Makefile"
    fi
    # Our logo instead of the penguin: the picture on the front panel from the
    # first second until hash-hammer-display draws (files/make-logo.sh).
    install -m 0644 "${UNPACKDIR}/hash-hammer-logo.ppm" "${S}/drivers/video/logo/logo_linux_clut224.ppm" || \
        bbfatal "could not install hash-hammer-logo.ppm into the kernel tree"
}

# A miner without one of these options looks fine but cannot do its job (the
# October 2026 image had GPIO_CDEV_V1 off and could not control a hashboard).
# Stop the build instead of shipping such a kernel.
HH_REQUIRED_KCONFIG = "\
    GPIO_CDEV=y GPIO_CDEV_V1=y \
    I2C_CHARDEV=y,m I2C_RK3X=y,m \
    SERIAL_8250_DW=y SERIAL_8250_NR_UARTS=8 SERIAL_8250_RUNTIME_UARTS=8 \
    FB_TFT_ST7789V=y FB_DEVICE=y SPI_ROCKCHIP=y PL330_DMA=y \
    LOGO_LINUX_CLUT224=y FRAMEBUFFER_CONSOLE=y \
    STMMAC_ETH=y,m DWMAC_ROCKCHIP=y,m MOTORCOMM_PHY=y,m REALTEK_PHY=y,m \
    MMC_DW_ROCKCHIP=y \
    ROCKCHIP_THERMAL=y ARM_SCMI_CPUFREQ=y,m \
    DW_WATCHDOG=y \
    EXT4_FS=y VFAT_FS=y,m \
    DM_VERITY=y BLK_DEV_LOOP=y SQUASHFS=y,m SQUASHFS_ZSTD=y OVERLAY_FS=y \
    EFI_PARTITION=y DEVTMPFS_MOUNT=y WATCHDOG_HANDLE_BOOT_ENABLED=y \
    RTC_DRV_RK808=y PSTORE_RAM=y SOFTLOCKUP_DETECTOR=y \
    TUN=y,m IP_MULTIPLE_TABLES=y IPV6_MULTIPLE_TABLES=y NF_TABLES=y,m NF_TABLES_IPV4=y NFT_CT=y,m NFT_MASQ=y,m \
"
do_configure:append:hash-hammer() {
    for want in ${HH_REQUIRED_KCONFIG}; do
        opt="CONFIG_${want%%=*}"
        have=$(sed -n "s/^${opt}=//p" "${B}/.config")
        case ",${want#*=}," in
            *",${have:-n},"*) ;;
            *) bbfatal "kernel option ${opt} is '${have:-n}', the miner needs '${want#*=}' (see linux-yocto_%.bbappend)" ;;
        esac
    done
}

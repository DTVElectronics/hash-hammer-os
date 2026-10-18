SUMMARY = "Hash Hammer miner OS image (Radxa Zero 3E)"
DESCRIPTION = "core-image-full-cmdline plus the hash-hammer mining stack: the \
native daemons, the Dioxus web UI, influxdb3, and their systemd service set."

# Start from the full cmdline image and add the hash-hammer stack.
require recipes-extended/images/core-image-full-cmdline.bb

# psplash draws on /dev/fb0, which on this board is the front-panel ST7789V
# owned by hash-hammer-display. Keep the panel for the display service only.
IMAGE_FEATURES:remove = "splash"

IMAGE_INSTALL:append = " \
    hash-hammer-daemons \
    hash-hammer-ui \
    influxdb3 \
    hash-hammer-config \
    hash-hammer-firstboot \
    hash-hammer-os-conf \
    hash-hammer-growfs \
"

# Kernel modules. The machine adds kernel-modules to MACHINE_EXTRA_RRECOMMENDS,
# but only packagegroup-base reads that and core-image-full-cmdline does not
# pull packagegroup-base, so the June image shipped *no* modules at all. With
# the linux-next defconfig that left the board without its Ethernet MAC
# (stmmac / stmmac-platform / dwmac-rk are =m), the PHY drivers, the SoC
# thermal driver, rockchipdrm, spidev and rtc-rk808. The Zero 3E is
# Ethernet-only, so that meant no network at all. Install the whole set
# (udev autoloads them by DT modalias); trim to an explicit
# kernel-module-* list later if image size matters.
IMAGE_INSTALL:append = " kernel-modules"

# ca-certificates: the UI's reqwest/native-tls (GitHub release picker) and the
# daemon's TLS pool connections need a CA bundle. tzdata: zoneinfo for log and
# chart timestamps (the June image had none).
IMAGE_INSTALL:append = " ca-certificates tzdata"

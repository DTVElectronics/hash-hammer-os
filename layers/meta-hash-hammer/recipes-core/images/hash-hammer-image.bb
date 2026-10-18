SUMMARY = "Hash Hammer miner OS image (Radxa Zero 3E)"
DESCRIPTION = "core-image-full-cmdline plus the hash-hammer mining stack: the \
signed prebuilt release bundle (miner daemon, front-panel display, web UI, \
rollback watchdog, units, configs), influxdb3, first-boot provisioning and \
the OS policy."

# Start from the full cmdline image and add the hash-hammer stack.
require recipes-extended/images/core-image-full-cmdline.bb

# psplash draws on /dev/fb0, which on this board is the front-panel ST7789V
# owned by hash-hammer-display. Keep the panel for the display service only.
IMAGE_FEATURES:remove = "splash"

# hash-hammer-bundle installs the signed aarch64 release bundle as-is; no
# Rust is compiled for the hash-hammer apps (the old from-source
# hash-hammer-daemons / hash-hammer-ui recipes are gone, see git history).
IMAGE_INSTALL:append = " \
    hash-hammer-bundle \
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

# SSH: key-only, admin user hhadmin, keys from the HHSETUP partition
# (owner decision 2026-10-18, see recipes-core/hash-hammer-ssh).
IMAGE_INSTALL:append = " hash-hammer-ssh"

# Services core-image-full-cmdline brings but a miner does not use (review
# 14: open ports 2049/111, at and cron daemons). Their packages enable them
# with an explicit `systemctl enable` in their postinsts, so disable them
# after all postinsts and the preset-all of systemd_handle_machine_id ran.
# hash-hammer-os-conf's 10-hash-hammer-os.preset also says "disable" for
# them, so a later `systemctl preset-all` does not bring them back.
# cron is unused: logrotate runs from logrotate.timer, nothing installs
# cron jobs. The packages stay installed (packagegroup-core-full-cmdline
# requires them); trimming the base is part of the minimal-image work.
HH_DISABLED_UNITS = "nfs-server.service nfs-client.target rpcbind.service \
    rpcbind.socket atd.service crond.service"
ROOTFS_POSTPROCESS_COMMAND:append = " hh_disable_units"
hh_disable_units() {
    systemctl --root="${IMAGE_ROOTFS}" disable ${HH_DISABLED_UNITS}
}

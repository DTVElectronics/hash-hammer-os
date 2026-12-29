# Two systems on the card with a start counter: see files/hash-hammer.env.
# MACHINE_FEATURES has rk-u-boot-env (hash-hammer.conf), so meta-rockchip writes an
# fw_env.config and installs the tools; hh_fw_env_config replaces that file.
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI:append:hash-hammer = " \
    file://hash-hammer-uboot.cfg \
    file://hash-hammer.env \
    file://0001-watchdog-designware-accept-clocks-without-enable.patch \
"

do_configure:prepend:hash-hammer() {
    install -m 0644 ${UNPACKDIR}/hash-hammer.env ${S}/board/radxa/zero3-rk3566/hash-hammer.env
}

# Options that silently fall away when a dependency changes would leave a card
# that cannot go back to the old system: stop the build instead.
do_configure:append:hash-hammer() {
    for want in 'BOOTCOMMAND="run hh_boot"' ENV_IS_IN_MMC=y ENV_REDUNDANT=y ENV_SIZE=0x4000 \
        ENV_OFFSET=0x3f8000 ENV_OFFSET_REDUND=0x3fc000 CMD_SETEXPR=y CMD_PART=y \
        CMD_IMPORTENV=y DESIGNWARE_WATCHDOG=y WATCHDOG_AUTOSTART=y; do
        grep -qxF "CONFIG_$want" ${B}/.config || bbfatal "U-Boot option CONFIG_$want is missing"
    done
}

# Both copies of the counters, for fw_printenv / fw_setenv and RAUC.
hh_fw_env_config() {
    {
        echo "/dev/disk/by-partlabel/uboot_env 0x0000 0x4000"
        echo "/dev/disk/by-partlabel/uboot_env 0x4000 0x4000"
    } > ${UNPACKDIR}/fw_env.config
}
do_compile[postfuncs] += "hh_fw_env_config"

# An empty counter area for the card image. Not zeros: tools that skip empty blocks
# when they write a card would leave the counters of an older installation there.
do_deploy:append:hash-hammer() {
    head -c 32768 /dev/zero | tr '\0' '\377' > ${DEPLOYDIR}/hh-uboot-env-empty.bin
}

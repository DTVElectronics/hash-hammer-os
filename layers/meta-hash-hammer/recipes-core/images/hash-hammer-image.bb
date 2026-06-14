SUMMARY = "Hash Hammer miner OS image (Radxa Zero 3E)"
DESCRIPTION = "core-image-full-cmdline plus the hash-hammer mining stack: the \
native daemons, the Dioxus web UI, influxdb3, and their systemd service set."

# Start from the full cmdline image and add the hash-hammer stack.
require recipes-extended/images/core-image-full-cmdline.bb

IMAGE_INSTALL:append = " \
    hash-hammer-daemons \
    hash-hammer-ui \
    influxdb3 \
    hash-hammer-config \
    hash-hammer-growfs \
"

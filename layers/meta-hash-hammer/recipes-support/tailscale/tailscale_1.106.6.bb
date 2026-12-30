SUMMARY = "Tailscale: remote access to the miner over a private network"
DESCRIPTION = "Tailscale's official static arm64 programs. Off until the owner \
presses Connect on the dashboard's Remote access page, which makes \
/var/lib/tailscale; a factory reset takes that folder away again."
HOMEPAGE = "https://tailscale.com"
LICENSE = "BSD-3-Clause"

# Update it with every system release: tailscaled talks to the internet, and it
# cannot update itself here (the system is read-only).
SRC_URI = " \
    https://pkgs.tailscale.com/stable/tailscale_${PV}_arm64.tgz;name=programs \
    https://raw.githubusercontent.com/tailscale/tailscale/v${PV}/LICENSE;name=license;downloadfilename=tailscale-LICENSE-${PV} \
    file://tailscaled.service \
    file://networkd.conf \
"
SRC_URI[programs.sha256sum] = "76acc25127c51ea02241030e996e986144d8b9e1097140bba84bd37853ed0c28"
SRC_URI[license.sha256sum] = "a7ca6186a7963a0a60740f6047760eecd7a0234e8c38bd7e1e0bbcb324bda45b"
S = "${UNPACKDIR}/tailscale_${PV}_arm64"
LIC_FILES_CHKSUM = "file://${UNPACKDIR}/tailscale-LICENSE-${PV};md5=cadeae10a8856ddfdb129866b75b33e3"
UPSTREAM_CHECK_URI = "https://pkgs.tailscale.com/stable/"
UPSTREAM_CHECK_REGEX = "tailscale_(?P<pver>\d+(\.\d+)+)_arm64\.tgz"

COMPATIBLE_HOST = "aarch64.*-linux"

inherit systemd
SYSTEMD_SERVICE:${PN} = "tailscaled.service"
SYSTEMD_AUTO_ENABLE = "enable"

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install() {
    install -D -m 0755 ${S}/tailscaled ${D}${sbindir}/tailscaled
    install -D -m 0755 ${S}/tailscale ${D}${bindir}/tailscale
    install -D -m 0644 ${UNPACKDIR}/tailscaled.service ${D}${systemd_system_unitdir}/tailscaled.service
    install -D -m 0644 ${UNPACKDIR}/networkd.conf ${D}${systemd_unitdir}/networkd.conf.d/10-tailscale.conf
}
FILES:${PN} += "${systemd_unitdir}/networkd.conf.d"

# Routing goes through iproute2; the packet filter is set without a program.
RDEPENDS:${PN} = "iproute2 ca-certificates"

# Shipped byte for byte as released.
INHIBIT_PACKAGE_STRIP = "1"
INHIBIT_PACKAGE_DEBUG_SPLIT = "1"
INHIBIT_SYSROOT_STRIP = "1"
INSANE_SKIP:${PN} = "already-stripped ldflags"

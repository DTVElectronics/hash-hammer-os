SUMMARY = "InfluxDB 3 Core (influxdb3) time-series database"
DESCRIPTION = "InfluxData's official arm64 release of influxdb3 with the \
Python runtime it is linked against. Installed where the Debian installer \
(scripts/stage2.sh in the main repo) puts it, so the bundle's \
influxdb3-core.service works unchanged."
HOMEPAGE = "https://github.com/influxdata/influxdb"
LICENSE = "(Apache-2.0 | MIT) & PSF-2.0"
LIC_FILES_CHKSUM = "file://LICENSE-APACHE;md5=1836efb2eb779966696f473ee8540542 \
                    file://LICENSE-MIT;md5=4397d14116cc032eb68bf7b79ef60e79 \
                    file://python/LICENSE.md;md5=d0c9df20c8a9aaf31a0a03cbe4e5f76f"

# Upgrades are one way: once a newer version has opened the data, an older one
# cannot read it. Never lower this version, and copy the catalog before the
# first start of a newer one (needed for A/B system updates).
SRC_URI = "https://dl.influxdata.com/influxdb/releases/influxdb3-core-${PV}_linux_arm64.tar.gz"
SRC_URI[sha256sum] = "3d43aeca9056961abad41720fb39d04b61f99605039da0694d0e81b230e42581"
S = "${UNPACKDIR}/influxdb3-core-${PV}"
UPSTREAM_CHECK_URI = "https://github.com/influxdata/influxdb/tags"

COMPATIBLE_HOST = "aarch64.*-linux"

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install() {
    install -d ${D}/opt/hash-hammer/bin
    install -m 0755 ${S}/influxdb3 ${D}/opt/hash-hammer/bin/influxdb3

    # influxdb3 is linked against this libpython and starts it. The unit finds
    # it through LD_LIBRARY_PATH=/opt/hash-hammer/python/lib. Left out: headers,
    # static libraries, manuals, Tcl/Tk, tests and pip; no Python plugins are
    # used on the miner.
    install -d ${D}/opt/hash-hammer/python/lib
    cp -R --no-preserve=ownership ${S}/python/lib/libpython3* ${D}/opt/hash-hammer/python/lib/
    cp -R --no-preserve=ownership ${S}/python/lib/python3.13 ${D}/opt/hash-hammer/python/lib/
    cd ${D}/opt/hash-hammer/python/lib/python3.13
    rm -rf test idlelib tkinter turtledemo ensurepip lib2to3 site-packages/pip* config-3.13*
    rm -f lib-dynload/_tkinter*
    find ${D}/opt/hash-hammer/python -name '*.a' -delete
    find ${D}/opt/hash-hammer/python -name __pycache__ -type d -prune -exec rm -rf {} +
    install -m 0644 ${S}/python/LICENSE.md ${D}/opt/hash-hammer/python/LICENSE.md
    cp -R --no-preserve=ownership ${S}/python/licenses ${D}/opt/hash-hammer/python/licenses
}

FILES:${PN} = "/opt/hash-hammer/bin/influxdb3 /opt/hash-hammer/python"
RDEPENDS:${PN} = "libgcc"
DEPENDS = "virtual/libc libgcc"

# Shipped byte for byte as released.
INHIBIT_PACKAGE_STRIP = "1"
INHIBIT_PACKAGE_DEBUG_SPLIT = "1"
INHIBIT_SYSROOT_STRIP = "1"
SYSROOT_DIRS = ""
# Its private libraries must not satisfy other packages' dependencies.
EXCLUDE_FROM_SHLIBS = "1"
INSANE_SKIP:${PN} = "already-stripped ldflags file-rdeps dev-so libdir"

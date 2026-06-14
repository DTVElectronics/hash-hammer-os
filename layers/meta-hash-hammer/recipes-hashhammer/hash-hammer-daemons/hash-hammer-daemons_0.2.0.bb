SUMMARY = "Hash Hammer Bitcoin miner native daemons"
DESCRIPTION = "The hash-hammer mining daemon, the hash-hammer-display front panel \
UI, and the hash-hammer-rollback A/B update watchdog, cross-compiled from the \
hash-hammer Rust workspace."
HOMEPAGE = "https://github.com/DanielWarloch/hash-hammer"
LICENSE = "GPL-3.0-or-later"
LIC_FILES_CHKSUM = "file://LICENSE;md5=410f2c0bd162908079fda25264ad7b45"

# pkgconfig: several -sys build scripts (libudev-sys, drm-sys, fontconfig-sys,
# libxkbcommon) invoke the `pkg-config` binary to locate their target libs.
inherit cargo pkgconfig

# Source-only tarball: the workspace pruned to the three native daemons + their
# path deps. NOT vendored - cargo fetches crates.io and git dependencies itself
# during the build (network enabled below).
SRC_URI = "file://hash-hammer-daemons-${PV}.tar.zst"

# We are not vendoring: don't let the cargo class set up its own vendor config.
CARGO_DISABLE_BITBAKE_VENDORING = "1"

# Let cargo resolve/download dependencies online during do_compile, and don't
# force --frozen (the cargo class default), so this is a non-vendored build.
do_compile[network] = "1"
CARGO_BUILD_FLAGS = "-v --target ${RUST_HOST_SYS} ${BUILD_MODE} \
    --manifest-path=${CARGO_MANIFEST_PATH} \
    -p hash-hammer -p hash-hammer-display -p hash-hammer-rollback"

# hash-hammer-display links Slint (linuxkms-noseat backend, software renderer).
DEPENDS += "libinput libxkbcommon libdrm udev fontconfig freetype"

do_install() {
    install -d ${D}/opt/hash-hammer/bin
    for b in hash-hammer hash-hammer-display hash-hammer-rollback; do
        install -m 0755 ${B}/target/${CARGO_TARGET_SUBDIR}/$b \
            ${D}/opt/hash-hammer/bin/$b
    done
}

FILES:${PN} = "/opt/hash-hammer/bin"
INSANE_SKIP:${PN} += "already-stripped"

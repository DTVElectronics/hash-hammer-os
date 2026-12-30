SUMMARY = "Hash Hammer firmware (prebuilt, signed aarch64 release bundle)"
DESCRIPTION = "Installs a signed Hash Hammer release bundle as stage2.sh does: \
the hash-hammer miner daemon, hash-hammer-display (front panel), \
hash-hammer-ui (web UI + its public/ assets), hash-hammer-rollback, the \
ExecStopPost power-off guard, the systemd units, the DRM udev rule and the \
default configs. The binaries are installed byte-for-byte as signed; nothing \
is compiled here."
HOMEPAGE = "https://github.com/DTVElectronics/hash-hammer"
LICENSE = "GPL-3.0-only"
# The bundle's own LICENSE file (a reflowed GPL-3.0 text, hence not the
# common-licenses md5).
LIC_FILES_CHKSUM = "file://LICENSE;md5=410f2c0bd162908079fda25264ad7b45"

# --- Which bundle -----------------------------------------------------------
# The bundle is produced and signed by the main repo's release tooling
# (dist/hash-hammer-bundle-<describe>-aarch64-unknown-linux-gnu.tar.gz). It is
# ~40 MB, so it is NOT committed to git: put it (and its .sha256 sidecar) in
#     ${DL_DIR}/hash-hammer-bundle/
# i.e. <repo>/downloads/hash-hammer-bundle/ with this repo's local.conf.
# To move to a new release: copy the new tarball there, then update
# HH_BUNDLE_VERSION and HH_BUNDLE_SHA256 below, and rename this file to
# hash-hammer-bundle_<version>.bb.
# scripts/make-dev-bundle.sh sets these two and HH_BUNDLE_KEY for development programs.
HH_BUNDLE_VERSION ?= "0.3.4"
HH_BUNDLE_SHA256 ?= "f0b9fda5e7bb97c239ff5b356ddb8f0bfada5bc301783e0b04bf8b1d50fef73f"

PV = "${@d.getVar('HH_BUNDLE_VERSION').replace('-', '+')}"

HH_BUNDLE_NAME = "hash-hammer-bundle-${HH_BUNDLE_VERSION}-aarch64-unknown-linux-gnu"
HH_BUNDLE_DIR ?= "${DL_DIR}/hash-hammer-bundle"
FILESEXTRAPATHS:prepend = "${HH_BUNDLE_DIR}:"

# vendor-release.pub: the release signing key (raw ed25519, base64), copied
# from the main repo's keys/vendor-release.pub.
HH_BUNDLE_KEY ?= "vendor-release.pub"
SRC_URI = "file://${HH_BUNDLE_NAME}.tar.gz file://${HH_BUNDLE_KEY}"
S = "${UNPACKDIR}/${HH_BUNDLE_NAME}"

COMPATIBLE_HOST = "aarch64.*-linux"

# openssl-native: ed25519 signature check of manifest.json.
DEPENDS = "openssl-native"
# The binaries' NEEDED libs (readelf -d): libc/libm/ld-linux, libgcc_s
# (all four); libudev, libinput, libxkbcommon (hash-hammer-display). They need
# GLIBC_2.34+. DEPENDS makes their shlibs data visible to do_package, which
# then adds the runtime dependencies itself; the RDEPENDS spell them out.
DEPENDS += "virtual/libc libgcc systemd libinput libxkbcommon"
RDEPENDS:${PN} += "libgcc libudev libinput libxkbcommon"
# Units: influxdb3-core ExecStartPre uses bash, the display ExecStartPre uses
# seq (coreutils), the power-off guard uses grep. ca-certificates for the
# daemon's TLS pools and the UI's release check.
RDEPENDS:${PN} += "bash coreutils grep ca-certificates"
# hash-hammer-backup-import finds and mounts the HHSETUP partition.
RDEPENDS:${PN} += "util-linux-findmnt util-linux-lsblk util-linux-mount util-linux-umount gawk sed"
# hash-hammer-influx-wal-check: gzip for the checksum, find for empty files.
RDEPENDS:${PN} += "gzip findutils"
# Programs the miner and the web UI call: ip, ping, kill.
RDEPENDS:${PN} += "iproute2-ip iputils-ping procps"
# The display builds a keyboard map at start (libxkbcommon reads this data).
RDEPENDS:${PN} += "xkeyboard-config"

inherit systemd

# Verify before installing anything: the pinned tarball SHA-256, the ed25519
# signature over manifest.json, every app binary's SHA-256 and the public/
# tree hash against the manifest (same checks as the main repo's
# scripts/verify-bundle.sh). Any mismatch fails the build.
do_configure() {
    [ "${HH_BUNDLE_KEY}" = vendor-release.pub ] \
        || bbwarn "development programs (${HH_BUNDLE_VERSION}): do not give this image to an owner"
    tarball="${HH_BUNDLE_DIR}/${HH_BUNDLE_NAME}.tar.gz"
    got=$(sha256sum "$tarball" | cut -d' ' -f1)
    if [ "$got" != "${HH_BUNDLE_SHA256}" ]; then
        bbfatal "bundle $tarball has SHA-256 $got, expected ${HH_BUNDLE_SHA256}"
    fi

    cd ${S}
    v=${WORKDIR}/verify
    rm -rf $v && mkdir -p $v
    tr -d '[:space:]' < ${UNPACKDIR}/${HH_BUNDLE_KEY} | openssl base64 -d -A > $v/pub.raw
    [ "$(wc -c < $v/pub.raw)" -eq 32 ] || bbfatal "${HH_BUNDLE_KEY} is not a raw 32-byte ed25519 key"
    # SubjectPublicKeyInfo DER prefix for ed25519 (RFC 8410) + the raw key.
    { printf '\060\052\060\005\006\003\053\145\160\003\041\000'; cat $v/pub.raw; } > $v/pub.der
    openssl pkey -pubin -inform DER -in $v/pub.der -out $v/pub.pem
    openssl base64 -d -A -in manifest.json.sig -out $v/sig.bin
    openssl pkeyutl -verify -pubin -inkey $v/pub.pem -rawin \
        -in manifest.json -sigfile $v/sig.bin \
        || bbfatal "manifest.json signature does not verify against ${HH_BUNDLE_KEY}"

    grep -q "\"bundle_version\": *\"${HH_BUNDLE_VERSION}\"" manifest.json \
        || bbfatal "manifest bundle_version is not ${HH_BUNDLE_VERSION}"

    flat=$(tr -d '\n\r' < manifest.json)
    for b in hash-hammer hash-hammer-display hash-hammer-ui hash-hammer-rollback; do
        want=$(printf '%s' "$flat" \
            | grep -o "\"binary\": *\"bin/$b\", *\"sha256\": *\"[0-9a-f]*\"" \
            | grep -o '[0-9a-f]\{64\}')
        got=$(sha256sum bin/$b | cut -d' ' -f1)
        [ -n "$want" ] && [ "$got" = "$want" ] \
            || bbfatal "bin/$b SHA-256 $got does not match the manifest ($want)"
        bbnote "bin/$b sha256 $got OK"
    done

    want=$(sed -n 's/.*"public_sha256"[[:space:]]*:[[:space:]]*"\([0-9a-f]*\)".*/\1/p' manifest.json | head -n1)
    got=$(cd public && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum | sha256sum | cut -d' ' -f1)
    [ -n "$want" ] && [ "$got" = "$want" ] \
        || bbfatal "public/ tree hash $got does not match the manifest ($want)"
    bbnote "bundle ${HH_BUNDLE_VERSION}: signature and all manifest hashes OK"

    # A newer bundle may bring helper scripts or units this recipe does not
    # know. Stop and let a person decide, instead of leaving them out silently
    # (the InfluxDB power-cut check was missed that way).
    for f in libexec/*; do
        case " ${HH_LIBEXEC} ${HH_LIBEXEC_SKIP} " in
            *" $(basename $f) "*) ;;
            *) bbfatal "the bundle has a new helper script $f: add it to HH_LIBEXEC or HH_LIBEXEC_SKIP" ;;
        esac
    done
    for f in systemd/*.service systemd/*.timer systemd/*.target; do
        case " ${HH_UNITS} ${HH_UNITS_SKIP} " in
            *" $(basename $f) "*) ;;
            *) bbfatal "the bundle has a new unit $f: add it to HH_UNITS or HH_UNITS_SKIP" ;;
        esac
    done
}

# Helper scripts and units from the bundle: installed / known but left out.
# Left out are the Debian first-start and factory tools; this OS has its own
# (hash-hammer-firstboot), partly under the same unit names.
HH_LIBEXEC = "hash-hammer-poweroff hash-hammer-backup-import hash-hammer-influx-wal-check"
HH_LIBEXEC_SKIP = "hash-hammer-firstboot hash-hammer-factory-seal hh-stage2-lib.sh"
HH_UNITS = "hash-hammer.target hash-hammer.service hash-hammer-display.service \
    hash-hammer-ui.service influxdb3-core.service hash-hammer-backup-import.service \
    hash-hammer-rollback-boot.service hash-hammer-rollback@.service hash-hammer-rollback@.timer"
HH_UNITS_SKIP = "hash-hammer-firstboot.service hash-hammer-influx-retention.service"

do_compile[noexec] = "1"

# Layout = scripts/stage2.sh's:
#   /opt/hash-hammer/bin/{hash-hammer,hash-hammer-display,hash-hammer-ui,hash-hammer-rollback}
#   /opt/hash-hammer/bin/public/        (UI assets, next to the UI binary)
#   /opt/hash-hammer/libexec/hash-hammer-poweroff (ExecStopPost guard, outside
#                                       bin/ so OTA swaps never replace it)
#   units, udev rule, /etc/hash-hammer/*.json defaults, /var/lib/hash-hammer.
# Not installed: install/ (stage2 itself), dtbo/ (the panel is in the image's
# own DT, rk3566-hash-hammer.dts) and systemd/journald.conf.d (journald policy
# belongs to hash-hammer-os-conf: a second
# drop-in from the bundle would override it).
do_install() {
    install -d ${D}/opt/hash-hammer/bin
    for b in hash-hammer hash-hammer-display hash-hammer-ui hash-hammer-rollback; do
        install -m 0755 ${S}/bin/$b ${D}/opt/hash-hammer/bin/$b
    done
    cp -R --no-preserve=ownership ${S}/public ${D}/opt/hash-hammer/bin/public
    find ${D}/opt/hash-hammer/bin/public -type d -exec chmod 0755 {} +
    find ${D}/opt/hash-hammer/bin/public -type f -exec chmod 0644 {} +

    # Power-off guard, settings import from HHSETUP, InfluxDB power-cut check.
    install -d ${D}/opt/hash-hammer/libexec
    for f in ${HH_LIBEXEC}; do
        install -m 0755 ${S}/libexec/$f ${D}/opt/hash-hammer/libexec/$f
    done

    # What is installed, for support and for later updates.
    install -m 0644 ${S}/manifest.json ${D}/opt/hash-hammer/manifest.json
    # Licence of the font in the web files.
    install -d ${D}/opt/hash-hammer/licenses
    cp -R --no-preserve=ownership ${S}/licenses/. ${D}/opt/hash-hammer/licenses/

    install -d ${D}${systemd_system_unitdir}
    for f in ${HH_UNITS}; do
        install -m 0644 ${S}/systemd/$f ${D}${systemd_system_unitdir}/$f
    done

    install -d ${D}${sysconfdir}/udev/rules.d
    install -m 0644 ${S}/udev/*.rules ${D}${sysconfdir}/udev/rules.d/

    install -d ${D}${sysconfdir}/hash-hammer
    install -m 0644 ${S}/configs/hh_config.json ${S}/configs/chains.json \
        ${S}/configs/pools.json ${D}${sysconfdir}/hash-hammer/

    install -d ${D}/var/lib/hash-hammer/influxdb
    install -d ${D}/var/lib/hash-hammer/update-pending
    install -d ${D}/var/lib/hash-hammer/updates
    # Settings backups hold secrets: only root may read them.
    install -d -m 0700 ${D}/var/lib/hash-hammer/backups
    install -d -m 0700 ${D}/var/lib/hash-hammer/restore-pending
}

# Enabled at image time (systemctl preset/enable offline). The daemon units
# are WantedBy=hash-hammer.target, the target is WantedBy=multi-user.target;
# rollback@ units are templates started on demand by the updater.
SYSTEMD_SERVICE:${PN} = "hash-hammer.target hash-hammer.service \
    hash-hammer-display.service hash-hammer-ui.service influxdb3-core.service \
    hash-hammer-rollback-boot.service hash-hammer-backup-import.service"
SYSTEMD_AUTO_ENABLE = "enable"

FILES:${PN} = "/opt/hash-hammer ${systemd_system_unitdir} \
    ${sysconfdir}/udev/rules.d ${sysconfdir}/hash-hammer \
    /var/lib/hash-hammer"
CONFFILES:${PN} = "${sysconfdir}/hash-hammer/hh_config.json \
    ${sysconfdir}/hash-hammer/chains.json ${sysconfdir}/hash-hammer/pools.json"

# Ship the signed binaries byte-for-byte: no strip, no debug split (either
# would change the bytes the manifest signature and the OTA updater's
# sha256 checks cover). They are release builds, already stripped, linked
# by the main repo's toolchain (not OE's LDFLAGS).
INHIBIT_PACKAGE_STRIP = "1"
INHIBIT_PACKAGE_DEBUG_SPLIT = "1"
INHIBIT_SYSROOT_STRIP = "1"
INSANE_SKIP:${PN} += "already-stripped ldflags"

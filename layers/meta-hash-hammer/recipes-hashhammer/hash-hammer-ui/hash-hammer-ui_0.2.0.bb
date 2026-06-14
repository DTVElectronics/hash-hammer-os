SUMMARY = "Hash Hammer Dioxus 0.7 fullstack web UI (WASM client + axum server)"
HOMEPAGE = "https://github.com/DanielWarloch/hash-hammer"
LICENSE = "GPL-3.0-or-later"
LIC_FILES_CHKSUM = "file://LICENSE;md5=410f2c0bd162908079fda25264ad7b45"

# Full workspace source (the UI needs its path-dep crates + the workspace
# [patch]); not vendored - cargo/dx fetch crates.io + git deps online.
SRC_URI = "file://hash-hammer-ui-src-${PV}.tar.zst"
S = "${UNPACKDIR}/hash-hammer-ui-src-${PV}"

# OE's rust has no wasm32-unknown-unknown target and there is no dioxus-cli in
# the layers, so the Dioxus fullstack build cannot use the cargo class. Instead
# bootstrap rustup + dx and build online, using OE's cross toolchain + sysroot
# only as the aarch64 linker/lib provider for the server half.
inherit pkgconfig

# Native tooling for the bootstrap; aarch64 libs the fullstack server links
# (influxdb3 storage stack + tls), provided from the target sysroot.
DEPENDS += "curl-native ca-certificates-native"
DEPENDS += "openssl sqlite3 zstd bzip2 xz lz4 systemd"

do_compile[network] = "1"

RUSTUP_VERSION = "stable"
DIOXUS_CLI_VERSION = "0.7.9"

do_compile() {
    export RUSTUP_HOME="${WORKDIR}/rustup"
    export CARGO_HOME="${WORKDIR}/cargo_home"
    # Single PATH assignment: ${PATH} is the bitbake (OE-sanitised) PATH, so a
    # second "export PATH=${PATH}:..." would re-expand it and drop cargo_home.
    # rustup/dx and dioxus-cli build scripts also need a NATIVE compiler, so
    # expose the host's /usr/bin too (OE sanitises PATH to the native sysroot).
    export PATH="${CARGO_HOME}/bin:${PATH}:/usr/bin:/bin"

    # 1) rustup toolchain with the two targets dx needs.
    if [ ! -x "${CARGO_HOME}/bin/rustup" ]; then
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs -o "${WORKDIR}/rustup-init.sh"
        sh "${WORKDIR}/rustup-init.sh" -y --no-modify-path --profile minimal \
            --default-toolchain ${RUSTUP_VERSION}
    fi
    rustup target add wasm32-unknown-unknown aarch64-unknown-linux-gnu

    # OE exports CC/CFLAGS/... pointing at the aarch64 cross toolchain. Native
    # tool builds (dioxus-cli, build scripts, the wasm half) must NOT use those
    # or the cc crate feeds x86 flags like -m64 to aarch64-oe-linux-gcc. Clear
    # the generic compiler env so native builds fall back to the host gcc on
    # PATH; the aarch64 server half gets per-target cc vars below.
    unset CC CXX CPP AS LD CCLD AR NM RANLIB STRIP OBJCOPY OBJDUMP READELF \
          CFLAGS CXXFLAGS CPPFLAGS LDFLAGS TARGET_CFLAGS TARGET_LDFLAGS \
          CC_FOR_BUILD CXX_FOR_BUILD CPP_FOR_BUILD CFLAGS_FOR_BUILD BUILD_CC

    # 2) dioxus-cli (dx): use the official prebuilt x86_64 binary rather than
    #    compiling it (its native openssl-sys build needs host openssl headers).
    if [ ! -x "${CARGO_HOME}/bin/dx" ]; then
        curl --proto '=https' --tlsv1.2 -fsSL \
            -o "${WORKDIR}/dx.tar.gz" \
            "https://github.com/DioxusLabs/dioxus/releases/download/v${DIOXUS_CLI_VERSION}/dx-x86_64-unknown-linux-gnu.tar.gz"
        tar -xzf "${WORKDIR}/dx.tar.gz" -C "${WORKDIR}"
        dxbin=$(find "${WORKDIR}" -maxdepth 4 -type f -name dx -executable | head -1)
        install -d "${CARGO_HOME}/bin"
        install -m 0755 "$dxbin" "${CARGO_HOME}/bin/dx"
    fi
    dx --version

    # 3) aarch64 server half: link/compile its -sys crates with OE's cross
    #    toolchain + target sysroot, via cargo/cc per-target env (so native and
    #    wasm halves keep using the host gcc).
    export PKG_CONFIG_ALLOW_CROSS="1"
    export PKG_CONFIG_SYSROOT_DIR="${RECIPE_SYSROOT}"
    export PKG_CONFIG_PATH="${RECIPE_SYSROOT}${libdir}/pkgconfig:${RECIPE_SYSROOT}${datadir}/pkgconfig"
    export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="${STAGING_BINDIR_TOOLCHAIN}/${HOST_PREFIX}gcc"
    export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_RUSTFLAGS="-Clink-arg=--sysroot=${RECIPE_SYSROOT}"
    export CC_aarch64_unknown_linux_gnu="${STAGING_BINDIR_TOOLCHAIN}/${HOST_PREFIX}gcc"
    export CFLAGS_aarch64_unknown_linux_gnu="${TUNE_CCARGS} --sysroot=${RECIPE_SYSROOT}"
    export AR_aarch64_unknown_linux_gnu="${STAGING_BINDIR_TOOLCHAIN}/${HOST_PREFIX}ar"

    cd "${S}"
    DIOXUS_LOG=info dx build --package hash-hammer-ui --release \
        @client --web --target wasm32-unknown-unknown --debug-symbols=false \
        @server --server --target aarch64-unknown-linux-gnu --debug-symbols=false
}

do_install() {
    install -d ${D}/opt/hash-hammer/bin
    # dx places the fullstack server binary and the web assets under target/dx.
    webdir="${S}/target/dx/hash-hammer-ui/release/web"
    server_bin=$(find "${webdir}" -maxdepth 3 -type f -executable \
        ! -name '*.wasm' ! -name '*.js' ! -name '*.css' ! -name '*.html' \
        ! -name '*.map' ! -name '*.d' | head -1)
    install -m 0755 "${server_bin}" ${D}/opt/hash-hammer/bin/hash-hammer-ui
    if [ -d "${webdir}/public" ]; then
        cp -r "${webdir}/public" ${D}/opt/hash-hammer/bin/public
    fi
}

FILES:${PN} = "/opt/hash-hammer/bin"
INSANE_SKIP:${PN} += "already-stripped"
# Built with a rustup toolchain (not OE rust), so OE's path remapping/ldflags
# aren't applied: the server binary + wasm embed build paths. Harmless at
# runtime; skip the corresponding QA checks.
INSANE_SKIP:${PN} += "ldflags buildpaths"

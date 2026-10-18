SUMMARY = "InfluxDB 3 Core (influxdb3) time-series database"
DESCRIPTION = "The influxdb3 server binary, built from InfluxData's influxdb \
source at the revision pinned by the hash-hammer UI's influxdb3 client."
HOMEPAGE = "https://github.com/influxdata/influxdb"
LICENSE = "Apache-2.0 | MIT"
LIC_FILES_CHKSUM = "file://LICENSE-APACHE;md5=1836efb2eb779966696f473ee8540542 \
                    file://LICENSE-MIT;md5=4397d14116cc032eb68bf7b79ef60e79"

inherit cargo pkgconfig

# Build from source. The UI client pins an older rev (pyo3 0.24, needs Python
# <=3.13), but OE wrynose ships Python 3.14, so use influxdb main (pyo3 0.28,
# supports 3.14). The standalone DB talks HTTP to the client, so version skew
# is fine. Pinned main HEAD as of 2026-06-14:
SRC_URI = "git://github.com/influxdata/influxdb.git;protocol=https;nobranch=1"
SRCREV = "b31dae116cca4a5363a87734b9ee13c2911b5208"

# Non-vendored: cargo fetches crates.io + git deps online during do_compile.
CARGO_DISABLE_BITBAKE_VENDORING = "1"
do_compile[network] = "1"
# Fetch git dependencies with the git CLI instead of cargo's built-in libgit2:
# in the 2026-10-18 build libgit2 failed twice on datafusion's parquet-testing
# submodule ("Could not resolve host: github.com" right after a successful
# fetch from the same host), while host git fetched the same rev fine.
export CARGO_NET_GIT_FETCH_WITH_CLI = "true"
export CARGO_NET_RETRY = "10"
# The third attempt then died on one crates.io sparse-index request timing
# out at cargo's 30 s default with 0 bytes; be patient and avoid HTTP/2
# multiplexing (hundreds of streams on one connection).
export CARGO_HTTP_TIMEOUT = "300"
export CARGO_HTTP_MULTIPLEXING = "false"
CARGO_BUILD_FLAGS = "-v --target ${RUST_HOST_SYS} ${BUILD_MODE} \
    --manifest-path=${CARGO_MANIFEST_PATH} -p influxdb3"

# protoc for prost-build; C deps the storage/compression stack links.
DEPENDS += "protobuf-native openssl zstd zlib"
export PROTOC = "${STAGING_BINDIR_NATIVE}/protoc"

# influxdb3 embeds CPython (pyo3) for its processing-engine plugins. Point pyo3
# at the target python in the sysroot for cross-compiling. OE's python is 3.14,
# newer than pyo3 0.24's official max (3.13), so allow forward compatibility.
DEPENDS += "python3"
export PYO3_CROSS_LIB_DIR = "${RECIPE_SYSROOT}${libdir}"
export PYO3_CROSS_PYTHON_VERSION = "3.14"

# iox_query_udf's build.rs downloads a prebuilt datafusion-udf-wasm ELF named by
# the rust target triple (influxdb's own build does this). OE's triple is
# aarch64-oe-linux-gnu but upstream publishes aarch64-unknown-linux-gnu, so
# normalise the triple in that lookup.
do_configure:prepend() {
    if [ -f "${S}/core/iox_query_udf/build.rs" ]; then
        sed -i 's|std::env::var("TARGET").unwrap()|std::env::var("TARGET").unwrap().replace("-oe-linux", "-unknown-linux")|g' \
            "${S}/core/iox_query_udf/build.rs"
    fi
}

do_install() {
    install -d ${D}/opt/hash-hammer/bin
    install -m 0755 ${B}/target/${CARGO_TARGET_SUBDIR}/influxdb3 \
        ${D}/opt/hash-hammer/bin/influxdb3
}

FILES:${PN} = "/opt/hash-hammer/bin"
INSANE_SKIP:${PN} += "already-stripped"
# Embedded CPython (processing engine) needs the python runtime at runtime.
RDEPENDS:${PN} += "python3-core"

FILESEXTRAPATHS:prepend := "${THISDIR}/files:${HH_OS_KEYS}:"
PACKAGE_ARCH = "${MACHINE_ARCH}"

# Update files must be signed by a certificate of this authority.
RAUC_KEYRING_FILE = "ca.cert.pem"

do_install:prepend() {
    sed -i 's/@COMPATIBLE@/${HH_OS_COMPATIBLE}/' ${UNPACKDIR}/system.conf
}
do_install:append() {
    # A public key only, but say it: a miner with the development authority takes
    # updates from everybody who has the development key.
    if openssl x509 -in ${UNPACKDIR}/ca.cert.pem -noout -subject 2>/dev/null | grep -qi development; then
        bbwarn "This image trusts the DEVELOPMENT update key. Do not give it to an owner."
    fi
}
DEPENDS += "openssl-native"

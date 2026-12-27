SUMMARY = "README.txt on the HHSETUP drive of the SD card"
DESCRIPTION = "Tells the owner, who opens the card on a PC, what the drive is \
for. Only deployed: the image puts it on the FAT partition (IMAGE_BOOT_FILES)."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

SRC_URI = "file://README.txt"
S = "${UNPACKDIR}"

inherit deploy nopackages

do_configure[noexec] = "1"
do_compile[noexec] = "1"
do_install[noexec] = "1"

# CRLF line ends: Notepad on older Windows shows the file on one line without.
do_deploy() {
    sed 's/$/\r/' ${S}/README.txt > ${DEPLOYDIR}/hhsetup-README.txt
}
addtask deploy after do_unpack before do_build

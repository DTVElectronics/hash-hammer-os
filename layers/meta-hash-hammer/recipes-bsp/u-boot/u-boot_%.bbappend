# meta-rockchip pins u-boot to Kwiboo's rk3xxx-2024.07 branch. Two problems:
#  1. The pinned commit (8cdf606e) was rebased away upstream (survives only as
#     tag rk3xxx-2024.07-wip-8cdf606), so do_fetch fails.
#  2. That 2024.07-era U-Boot can't build its scripts/dtc/pylibfdt SWIG wrapper
#     with oe-core master's SWIG 4.4.1 (SWIG_Python_AppendOutput gained a 3rd
#     arg in SWIG 4.3), so do_compile fails.
#
# Fix both by moving the source forward to Kwiboo's rk3xxx-2025.04 branch, which
# still carries radxa-zero-3 support and includes the SWIG-4.3+ pylibfdt fix.
# meta-hash-hammer has higher BBFILE_PRIORITY than meta-rockchip, so these
# overrides are applied last. rk3xxx-2025.04 tip as of 2026-06-14:
SRC_URI:radxa-zero-3 = "git://github.com/Kwiboo/u-boot-rockchip.git;protocol=https;branch=rk3xxx-2025.04;name=Kwiboo"
SRCREV:radxa-zero-3 = "228e9e5b3502ec0e3aac3fae38d9d99f77e9ede1"

# binman/control.py in this U-Boot still imports pkg_resources, which oe-core
# master's setuptools 82 (with Python 3.14) no longer provides, so do_compile's
# binman step dies with ModuleNotFoundError. Mainline U-Boot later replaced it
# with plain os access; do the same here. (Only relevant on the wrynose port.)
do_configure:prepend:radxa-zero-3() {
    if grep -q 'import pkg_resources' ${S}/tools/binman/control.py; then
        sed -i \
            -e '/^import pkg_resources$/d' \
            -e "s|pkg_resources.resource_string(__name__, 'missing-blob-help')|open(os.path.join(os.path.dirname(__file__), 'missing-blob-help'), 'rb').read()|" \
            -e "s|pkg_resources.resource_listdir(__name__, 'etype')|os.listdir(os.path.join(os.path.dirname(__file__), 'etype'))|" \
            ${S}/tools/binman/control.py
    fi
}

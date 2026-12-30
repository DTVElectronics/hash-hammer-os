# Direct output to the screen only: no window system, no remote control over D-Bus.
PACKAGECONFIG = "drm"

# Mouse on this board; only our own pages. See the patches.
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI += "file://0001-drm-make-a-mouse-work-on-screens-without-a-cursor-plane.patch \
            file://0002-launcher-stay-on-one-site.patch"

# cog loads them by name when it runs, so the build does not see that it needs them.
RDEPENDS:${PN} += "libegl-mesa libgles2-mesa mesa-megadriver xkeyboard-config"

# Only the driver of our GPU (Mali-G52, panfrost), only OpenGL ES, for the browser
# on HDMI. softpipe (drawing with the processor) is always built; it is what the
# emulator uses. No LLVM on the miner: libclc is needed for the build only.
PACKAGECONFIG:class-target = "opengl egl gles gbm wayland gallium panfrost libclc expat xmlconfig zlib"

# The browser process that draws finds the GPU through this Wayland extension, which
# Mesa no longer builds by default (wpebackend-fdo has no newer way).
EXTRA_OEMESON:append:class-target = " -Dlegacy-wayland=bind-wayland-display"

FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI += "file://0001-egl-no-wl_drm-without-a-render-device.patch"

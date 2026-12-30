# The browser engine for the dashboard on HDMI.
#
# Security updates: WebKit gets fixes about every month, for the newest stable
# series only. Put the newest 2.x.y (even x) and its checksum from
# https://wpewebkit.org/release/ here, or move the pin of meta-webkit in
# layers/clone-all.sh when that has it, and build. See docs/hdmi.md.
PV = "2.54.6"
SRC_URI[tarball.sha256sum] = "4f13364740c9fb2d406fb838f5d0369cfc7e9e8037fee5f42b3c7283ac36ffcb"

# As small as a page of ours needs it. Left out: video, sound, camera, WebRTC, game
# controllers, speech, spelling, hyphenation, screen readers, PDF, remote control and
# remote inspection, rare picture formats. JavaScript compilers stay in: the page is
# a WebAssembly program and would be many times slower without them.
# wpe-platform(-drm) is the engine's own way to draw on a screen without cog. cog
# does not use it yet; it stays in as the way out when the old interface goes.
PACKAGECONFIG = "dfg-jit gbm jit journald unified-builds woff2 \
    wpe-legacy-api wpe-platform wpe-platform-drm"
EXTRA_OECMAKE:append = " -DENABLE_XSLT=OFF -DUSE_GSTREAMER=OFF"

# This one recipe needs up to 1.5 GB of memory per compiler.
PARALLEL_MAKE:pn-wpewebkit ?= "-j 8"

# The page brings its own font; DejaVu Sans is for signs that font does not have.
RRECOMMENDS:${PN}:remove = "ttf-dejavu-sans-mono ttf-dejavu-serif"

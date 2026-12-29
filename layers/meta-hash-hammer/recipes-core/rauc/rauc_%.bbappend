# hh-os-confirm marks a system good, and only when the miner works.
RRECOMMENDS:${PN}:remove = "${PN}-mark-good squashfs-tools"
PACKAGECONFIG = "service network streaming json nocreate"

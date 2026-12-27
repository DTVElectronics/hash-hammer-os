# Sourced helpers: the HHSETUP drive (small FAT partition) of the boot card.
# Env (tests only): HH_SETUP_DEV, HH_SKIP_MOUNT=1 + HH_SETUP_MNT.
MNT="${HH_SETUP_MNT:-/run/hh-setup}"

# The HHSETUP partition of the disk we booted from (not some USB stick that
# happens to carry the same label).
find_setup_dev() {
    [ -n "${HH_SETUP_DEV:-}" ] && { echo "$HH_SETUP_DEV"; return 0; }
    root=$(findmnt -no SOURCE / 2>/dev/null) || return 1
    disk=$(lsblk -no PKNAME "$root" 2>/dev/null | head -n1)
    [ -n "$disk" ] || return 1
    i=0
    while [ $i -lt 20 ]; do
        dev=$(lsblk -lnpo NAME,PARTLABEL "/dev/$disk" 2>/dev/null | awk '$2 == "hhsetup" { print $1; exit }')
        [ -n "$dev" ] && [ -b "$dev" ] && { echo "$dev"; return 0; }
        i=$((i + 1)); sleep 0.5
    done
    return 1
}

# Mount HHSETUP at $MNT with option $1 (ro or rw). Returns 1 with the reason in
# SETUP_WHY.
setup_mount() {
    [ "${HH_SKIP_MOUNT:-0}" = 1 ] && return 0
    dev=$(find_setup_dev) || { SETUP_WHY="no HHSETUP partition on the boot disk"; return 1; }
    mkdir -p "$MNT"
    mount -t vfat -o "$1,nosuid,nodev,noexec,umask=077" "$dev" "$MNT" && return 0
    SETUP_WHY="could not mount HHSETUP ($dev)"
    return 1
}

setup_umount() {
    [ "${HH_SKIP_MOUNT:-0}" = 1 ] && return 0
    umount "$MNT" 2>/dev/null || umount -l "$MNT"
    rmdir "$MNT" 2>/dev/null
}

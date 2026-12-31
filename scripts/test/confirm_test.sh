#!/bin/sh
# hh-os-confirm and hh-os-pre-install with stand-ins for the boot settings, RAUC and the
# miner: sh scripts/test/confirm_test.sh
set -u
files=$(cd "$(dirname "$0")/../../layers/meta-hash-hammer/recipes-core/hash-hammer-ab/files" && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fails=0
ok() { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; fails=$((fails + 1)); }

mkdir "$T/bin"
# Like the real program: while the settings cannot be read it takes the built-in ones,
# without any of ours, and reports success. $T/late counts such calls.
cat > "$T/bin/fw_printenv" <<END
#!/bin/sh
n=\$(cat "$T/late"); [ "\$n" -gt 0 ] && { echo \$((n - 1)) > "$T/late"; echo "Cannot read environment, using default" >&2; echo; exit 0; }
sed -n "s/^\$2=//p" "$T/env" | grep . || echo
END
cat > "$T/bin/fw_setenv" <<END
#!/bin/sh
[ -e "$T/readonly" ] && { echo "Error storing the env" >&2; exit 0; }
sed -i "/^\$1=/d" "$T/env"; [ -z "\${2:-}" ] || echo "\$1=\$2" >> "$T/env"
END
cat > "$T/bin/rauc" <<END
#!/bin/sh
echo "\$*" >> "$T/rauc"
END
printf '#!/bin/sh\necho "systemctl $*" >> "%s/rauc"\n' "$T" > "$T/bin/systemctl"
printf '#!/bin/sh\n' > "$T/bin/sync"; printf '#!/bin/sh\nexec /bin/sleep 0.01\n' > "$T/bin/sleep"
chmod +x "$T/bin/"*
cat > "$T/lib.sh" <<END
. "$files/hh-os-lib.sh"
OS=$T/os
RESULT=\$OS/last-update
booted_slot() { echo B; }
os_build() { echo new; }
miner_health() { cat "$T/health"; }
web_page_answers() { true; }
END

# start <calls that cannot read the settings> <trial> <health>
start() {
    rm -rf "$T/os" "$T/rauc" "$T/readonly"; mkdir "$T/os"; : > "$T/rauc"; echo ok > "$T/os/health-before"
    echo "$1" > "$T/late"; echo "$3" > "$T/health"
    printf 'BOOT_ORDER=B A\nBOOT_A_LEFT=6\nBOOT_B_LEFT=2\n' > "$T/env"
    [ -z "$2" ] || echo "hh_trial=$2" >> "$T/env"
}
confirm() {
    PATH="$T/bin:$PATH" HH_OS_LIB="$T/lib.sh" HH_CONFIRM_STEADY=0 HH_CONFIRM_LIMIT=0 \
        timeout 20 sh "$files/hh-os-confirm" > "$T/out" 2>&1
}
trial() { sed -n 's/^hh_trial=//p' "$T/env"; }

for late in 0 1 5; do
    start $late B ok; confirm
    if [ "$(cat "$T/rauc")" = "status mark-good booted" ] && [ -z "$(trial)" ] && grep -q result=ok "$T/os/last-update"
    then ok "new system that works is confirmed (settings late: $late)"
    else bad "new system that works is confirmed (settings late: $late)"; cat "$T/out" "$T/rauc" "$T/env"; fi

    start $late B none; confirm
    if ! grep -q mark-good "$T/rauc" && grep -q "mark-bad booted" "$T/rauc" && [ "$(trial)" = failed ]
    then ok "new system that does not work is given up (settings late: $late)"
    else bad "new system that does not work is given up (settings late: $late)"; cat "$T/out" "$T/rauc" "$T/env"; fi

    start $late "" none; confirm
    if [ "$(cat "$T/rauc")" = "status mark-good booted" ]
    then ok "proven system is confirmed at once (settings late: $late)"
    else bad "proven system is confirmed at once (settings late: $late)"; cat "$T/out" "$T/rauc"; fi
done

# Before an update is written: B runs, A gets the new one.
pre_install() {
    sed "s#^\. /usr/libexec.*#. $T/lib.sh#" "$files/hh-os-pre-install" > "$T/pre"
    mkdir -p "$T/mnt"; echo x > "$T/mnt/f"
    PATH="$T/bin:$PATH" RAUC_BUNDLE_MOUNT_POINT="$T/mnt" sh "$T/pre" > "$T/out" 2>&1
}
start 0 "" ok
if pre_install && [ "$(trial)" = A ]; then ok "the new system is put on trial"; else bad "the new system is put on trial"; cat "$T/out"; fi
start 0 B ok
if ! pre_install; then ok "no update while the running system is on trial"; else bad "no update while the running system is on trial"; fi
start 99 "" ok
if ! pre_install && [ -z "$(trial)" ]; then ok "no update when the settings cannot be read"; else bad "no update when the settings cannot be read"; fi
start 0 "" ok; : > "$T/readonly"
if ! pre_install; then ok "no update when the trial cannot be written"; else bad "no update when the trial cannot be written"; fi

[ "$fails" = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }

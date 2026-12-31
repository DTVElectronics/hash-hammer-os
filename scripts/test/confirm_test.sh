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
[ ! -e "$T/rauc-fails" ] || { cat "$T/rauc-fails" >&2; exit 1; }
END
cat > "$T/bin/systemctl" <<END
#!/bin/sh
echo "systemctl \$*" >> "$T/rauc"
END
printf '#!/bin/sh\necho 0\n' > "$T/bin/id"; printf '#!/bin/sh\n' > "$T/bin/dumpe2fs"
printf '#!/bin/sh\n' > "$T/bin/sync"; printf '#!/bin/sh\nexec /bin/sleep 0.01\n' > "$T/bin/sleep"
chmod +x "$T/bin/"*
cat > "$T/lib.sh" <<END
. "$files/hh-os-lib.sh"
OS=$T/os
LOCK=$T/lock
RESULT=\$OS/last-update
booted_slot() { echo B; }
os_build() { echo new; }
miner_health() { cat "$T/health"; }
web_page_answers() { true; }
END

# start <calls that cannot read the settings> <trial> <health>
start() {
    rm -rf "$T/os" "$T/rauc" "$T/readonly" "$T/rauc-fails"; mkdir "$T/os"; : > "$T/rauc"; echo ok > "$T/os/health-before"
    echo "$1" > "$T/late"; echo "$3" > "$T/health"
    printf 'BOOT_ORDER=B A\nBOOT_A_LEFT=6\nBOOT_B_LEFT=2\n' > "$T/env"
    [ -z "$2" ] || echo "hh_trial=$2" >> "$T/env"
}
confirm() {
    PATH="$T/bin:$PATH" HH_OS_LIB="$T/lib.sh" HH_CONFIRM_STEADY=0 HH_CONFIRM_LIMIT=0 \
        timeout 20 sh "$files/hh-os-confirm" > "$T/out" 2>&1
}
trial() { get hh_trial; }
get() { sed -n "s/^$1=//p" "$T/env"; }
result() { sed -n "s/^$1=//p" "$T/os/last-update" 2>/dev/null; }
# check <text> <command>...
check() { text=$1; shift; if "$@"; then ok "$text"; else bad "$text"; cat "$T/out" "$T/rauc" "$T/env" "$T/os/last-update" 2>/dev/null; fi; }
is() { [ "$1" = "$2" ] || { echo "     got '$1', want '$2'"; return 1; }; }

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

# A new system that does not work must not count as proven at its next start, also when
# the updater does not answer. The boot loader starts nothing without tries left.
start 0 B none; echo "no answer" > "$T/rauc-fails"; confirm
check "given up without the updater: no tries left" is "$(get BOOT_B_LEFT) $(trial)" "0 failed"
check "given up without the updater: restart" grep -q "systemctl reboot" "$T/rauc"

# The power goes away in between: the old system (A) runs, the new one had written why.
as_a() { sed -i 's/echo B;/echo A;/' "$T/lib.sh"; confirm; sed -i 's/echo A;/echo B;/' "$T/lib.sh"; }
start 0 B ok; sed -i 's/^BOOT_B_LEFT=.*/BOOT_B_LEFT=0/' "$T/env"
printf 'result=failed\nreason=The miner did not work with the new system: none\n' > "$T/os/last-update"
as_a
check "the reason of the new system is kept" is "$(result reason)" "The miner did not work with the new system: none"
check "and its trial is over" is "$(trial)" ""
start 0 B ok; as_a
check "a new system that never started" is "$(result result) $(result reason)" "failed The new system did not start."
start 0 B ok; sed -i 's/^BOOT_ORDER=.*/BOOT_ORDER=A/' "$T/env"; as_a
check "an interrupted installation" is "$(result result)" "interrupted"

# hh-os-update: B runs.
update() {
    sed "s#^\. /usr/libexec.*#. $T/lib.sh#" "$files/hh-os-update" > "$T/update"
    PATH="$T/bin:$PATH" sh "$T/update" "$@" > "$T/out" 2>&1
}
: > "$T/file"
busy() { start 0 "$1" ok; echo "Already processing a different method" > "$T/rauc-fails"; }
busy ""; update install "$T/file"
check "an update that is refused leaves no trial" is "$? $(trial)" "1 "
# The updater goes on with an installation when the program that asked for it has died.
busy A; update install "$T/file"
check "a second update does not end the trial of the first" is "$? $(trial)" "1 A"
start 0 "" ok
( flock 9; update install "$T/file"; echo "$?" > "$T/code" ) 9> "$T/lock"
check "only one update at a time" is "$(cat "$T/code") $(cat "$T/rauc")" "1 "
start 0 "" ok; update install "$T/file" --restart
check "installs and restarts" is "$? $(tr '\n' ' ' < "$T/rauc")" "0 install $T/file systemctl reboot "
start 0 "" ok; update go-back
check "goes back" is "$? $(tr '\n' ' ' < "$T/rauc") $(result result)" "0 status mark-active other systemctl reboot  went-back"
start 0 "" ok; sed -i 's/^BOOT_A_LEFT=.*/BOOT_A_LEFT=0/' "$T/env"; update go-back
check "never goes back to a system that did not work or is half written" is "$? $(cat "$T/rauc")" "1 "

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

#!/bin/sh
# hh-panel-turn with a stand-in for the boot settings: sh scripts/test/panel_turn_test.sh
set -u
files=$(cd "$(dirname "$0")/../../layers/meta-hash-hammer/recipes-core/hash-hammer-ab/files" && pwd)
env_file=$files/../../../recipes-bsp/u-boot/files/hash-hammer.env
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fails=0
check() { if [ "$2" = "$3" ]; then echo "ok   - $1"; else echo "FAIL - $1: '$2', not '$3'"; fails=$((fails + 1)); fi; }

mkdir "$T/bin"
cat > "$T/bin/fw_printenv" <<END
#!/bin/sh
n=\$(cat "$T/late"); [ "\$n" -gt 0 ] && { echo \$((n - 1)) > "$T/late"; echo; exit 0; }
sed -n "s/^\$2=//p" "$T/env" | grep . || echo
END
cat > "$T/bin/fw_setenv" <<END
#!/bin/sh
echo x >> "$T/writes"
grep -v "^\$1=" "$T/env" > "$T/env.new"; printf '%s=%s\n' "\$1" "\$2" >> "$T/env.new"; mv "$T/env.new" "$T/env"
END
printf '#!/bin/sh\nexec /bin/sleep 0.01\n' > "$T/bin/sleep"
chmod +x "$T/bin/"*

normal=$(sed -n 's/^hh_load_fdt=//p' "$env_file")
start() { echo "$1" > "$T/late"; printf 'BOOT_ORDER=A B\nhh_load_fdt=%s\n' "$2" > "$T/env"; : > "$T/writes"; }
turn() {
    printf '%s\n' "$1" > "$T/display.json"
    PATH="$T/bin:$PATH" HH_OS_LIB="$files/hh-os-lib.sh" HH_DISPLAY_CONFIG="$T/display.json" sh "$files/hh-panel-turn" > "$T/out" 2>&1
}
now() { sed -n 's/^hh_load_fdt=//p' "$T/env"; }
writes() { wc -l < "$T/writes" | tr -d ' '; }

[ -n "$normal" ] || { echo "FAIL - no hh_load_fdt in $env_file"; exit 1; }
turned=$(echo "$normal" | sed 's#/boot/#/boot/turned-#')" || $normal"
for late in 0 3; do
    start $late "$normal"; turn '{ "display": { "upside_down": true } }'
    check "upside down: the turned device tree first, then the normal one (late: $late)" "$(now)" "$turned"
    turn '{"display":{"upside_down":true}}'
    check "nothing to do: nothing is written (late: $late)" "$(writes)" 1
    turn '{ "display": { "upside_down": false } }'
    check "back to normal: what the boot loader has built in (late: $late)" "$(now)" "$normal"
done
start 0 "something else"; turn '{ "display": {} }'
check "an unknown setting is left alone" "$(now) $(writes)" "something else 0"
start 0 "$turned"; rm -f "$T/display.json"; PATH="$T/bin:$PATH" HH_OS_LIB="$files/hh-os-lib.sh" HH_DISPLAY_CONFIG="$T/none" sh "$files/hh-panel-turn" > /dev/null
check "no settings (factory reset): back to normal" "$(now)" "$normal"
start 999 "$normal"; turn '{ "upside_down": true }'
check "settings of the boot loader never readable: nothing is written" "$? $(writes)" "1 0"

[ "$fails" = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }

# shellcheck shell=sh
# Shared by hh-os-confirm, hh-os-update and the updater's pre-install step.
OS=/data/os
RESULT=$OS/last-update

booted_slot() { sed -n 's/.*rauc\.slot=\([AB]\).*/\1/p' /proc/cmdline; }
other_slot() { case "$1" in A) echo B ;; B) echo A ;; esac; }
os_build() { sed -n 's/^BUILD_ID="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' /etc/os-release; }
env_get() { fw_printenv -n "$1" 2>/dev/null; }
# The system the boot loader looks at first.
first_slot() { env_get BOOT_ORDER | cut -d' ' -f1; }

# What the miner says about itself: "ok", "starting", "none" (no answer) or
# "bad <reason>".
miner_health() {
    out=$(curl -s -m 5 -w ' %{http_code}' http://127.0.0.1:8080/api/v1/system/health 2>/dev/null)
    case "${out##* }" in
        200) echo ok ;;
        ''|000) echo none ;;
        *)
            case "$out" in
                *'"starting"'*) echo starting ;;
                *) echo "bad $(echo "$out" | sed -n 's/.*"reason"[^"]*"\([^"]*\)".*/\1/p' | head -n 1)" ;;
            esac ;;
    esac
}

web_page_answers() { curl -s -m 5 -o /dev/null http://127.0.0.1:8124/; }

# write_result KEY=VALUE...: what became of the last update, for the owner.
write_result() {
    [ -d $OS ] || return 0
    printf '%s\n' "$@" "time=$(date -u '+%Y-%m-%d %H:%M') UTC" > $RESULT.new && sync && mv $RESULT.new $RESULT && sync
}

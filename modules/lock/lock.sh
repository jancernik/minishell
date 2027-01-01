#!/usr/bin/env bash
# Locks the session and returns once every monitor is covered, or fails loudly.
#
# The lock is a program of its own in a systemd service, so it depends neither on the
# shell nor on whatever asked for it. Hyprland keeps the session locked when that program
# ends, and only a lock program can open it again. The service therefore starts another
# one until Hyprland itself says that the session is open.
#
# It locks with the module's setting off as well, so that a changed or broken setting never
# leaves the computer open.
set -uo pipefail

self="$(readlink -f -- "${BASH_SOURCE[0]}")"
shell_dir="$(cd -- "$(dirname -- "$self")/../.." && pwd)"
# Exit codes of the service. After either, systemd leaves it ended.
done_code=0
gave_up_code=78

fail() {
    echo "minishell lock: $1" >&2
    if command -v notify-send >/dev/null; then
        timeout 2 notify-send -u critical -a minishell "The screen is not locked" "$1" || true
    fi
    exit 1
}

# Prints true, false, or nothing when Hyprland does not answer.
session_locked() {
    timeout 2 hyprctl locked 2>/dev/null | grep -xE 'true|false'
}

# Whether Hyprland lets a new lock replace one that it has already.
takeover_allowed() {
    [[ "$(timeout 2 hyprctl getoption misc:allow_session_lock_restore -j 2>/dev/null)" =~ \"(int|bool)\":\ *(1|true) ]]
}

allow_takeover() {
    timeout 2 hyprctl eval "hl.config({ misc = { allow_session_lock_restore = $1 } })" >/dev/null 2>&1
}

compositor_running() {
    local pid
    read -r pid <"$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.lock" 2>/dev/null || return 1
    kill -0 "$pid" 2>/dev/null
}

unit_state() {
    systemctl --user show -P ActiveState "$unit" 2>/dev/null
}

start_unit() {
    local name variables=()
    for name in WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_{RUNTIME_DIR,CONFIG_HOME,STATE_HOME} LANG LC_TIME; do
        [ -n "${!name:-}" ] && variables+=("--setenv=$name")
    done
    # A lock that stays silent for a minute hangs and is replaced. Waiting between starts
    # grows to five seconds, and systemd never stops trying by itself.
    systemd-run --user --quiet --no-block --unit="$unit" --description="minishell lock screen" \
        --service-type=notify "${variables[@]}" \
        -p NotifyAccess=all -p TimeoutStartSec=10 -p TimeoutStopSec=2 \
        -p WatchdogSec=60 -p WatchdogSignal=SIGKILL \
        -p Restart=always -p RestartPreventExitStatus="$done_code $gave_up_code" \
        -p RestartSec=200ms -p RestartSteps=5 -p RestartMaxDelaySec=5 -p StartLimitIntervalSec=0 \
        -p RuntimeDirectory="$unit" -p RuntimeDirectoryMode=0700 -p RuntimeDirectoryPreserve=restart \
        -p MemoryMax=2G -p MemorySwapMax=0 \
        "$self" --run
}

lock() {
    local starts=0 open=0 deadline=$((SECONDS + 25))
    command -v qs >/dev/null || fail "Quickshell is not installed."
    # Without these rules no password could ever open the lock.
    [ -f /etc/pam.d/system-auth ] || fail "/etc/pam.d/system-auth is missing."
    while [ "$SECONDS" -lt "$deadline" ]; do
        case "$(unit_state)" in
            # The service of a lock that was just opened may still be ending.
            active)
                [ "$(session_locked)" = true ] && return 0
                # One that does not end has lost the session to another lock.
                open=$((open + 1))
                [ "$open" -eq 30 ] && systemctl --user stop "$unit"
                ;;
            activating | deactivating | reloading) ;;
            *)
                # A service that failed may be one from before this call.
                [ "$starts" -ge 2 ] && break
                starts=$((starts + 1))
                systemctl --user reset-failed "$unit" 2>/dev/null
                # Another call may have started it in the meantime.
                start_unit 2>/dev/null
                ;;
        esac
        sleep 0.03
    done
    # The session is closed, and the service goes on trying to cover it.
    [ "$(session_locked)" = true ] && return 0
    fail "The lock screen did not start. See: journalctl --user -u $unit"
}

# Starts the lock after Hyprland came back locked from a crash, where nothing covers the
# screens or takes a password yet.
resume() {
    [ "$(session_locked)" = true ] || return 0
    [ "$(unit_state)" = active ] || lock
}

# One life of the lock program, inside the service.
run() {
    local state="$RUNTIME_DIRECTORY" tries=0 locked
    # Somebody opened the session in another way while the lock was being replaced.
    [ -e "$state/covered" ] && [ "$(session_locked)" = false ] && exit "$done_code"
    [ -e "$state/tries" ] && read -r tries <"$state/tries"
    echo $((tries + 1)) >"$state/tries"
    # After a failure the next one runs without what may have caused it: the graphics
    # driver, the settings and the face check.
    if [ "$tries" -gt 0 ]; then
        export MINISHELL_LOCK_SAFE=1 QT_QUICK_BACKEND=software
    fi
    # Hyprland refuses a lock for a session that is locked already, also when the program
    # that locked it is gone. This holds only until the screens are covered, because
    # any other lock could replace this one as well.
    if [ "$(session_locked)" != false ] && ! takeover_allowed; then
        touch "$state/takeover"
        allow_takeover true
    fi

    # Quickshell would start a program of its own after a crash, and load changed files.
    QS_DISABLE_CRASH_HANDLER=1 QS_DISABLE_FILE_WATCHER=1 qs --no-color -p "$shell_dir/lock.qml"

    for _ in 1 2 3 4 5; do
        locked="$(session_locked)"
        [ "$locked" = false ] && break
        compositor_running || exit "$done_code"
        sleep 0.1
    done
    [ "$locked" = false ] || exit 1
    [ -e "$state/covered" ] && exit "$done_code"
    # It never locked anything, and trying forever would lock a session in use later on.
    [ "$tries" -ge 2 ] && exit "$gave_up_code"
    exit 1
}

# The lock program calls this once every monitor is covered.
covered() {
    if [ -e "$RUNTIME_DIRECTORY/takeover" ]; then
        allow_takeover false
        rm -f "$RUNTIME_DIRECTORY/takeover"
    fi
    touch "$RUNTIME_DIRECTORY/covered"
    systemd-notify --ready
}

# The lock program calls this while it runs, and ends when this fails: the session was
# opened by something else, which Hyprland does not tell the program.
alive() {
    [ "$(session_locked)" = false ] && exit 1
    systemd-notify WATCHDOG=1
}

main() {
    : "${XDG_RUNTIME_DIR:=/run/user/$(id -u)}"
    [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && [ -n "${WAYLAND_DISPLAY:-}" ] || fail "Hyprland's environment is missing."
    unit="minishell-lock-$HYPRLAND_INSTANCE_SIGNATURE"
    case "${1:-}" in
        "") lock ;;
        --resume) resume ;;
        --run) run ;;
        --covered) covered ;;
        --alive) alive ;;
        *)
            echo "usage: lock.sh [--resume]" >&2
            exit 2
            ;;
    esac
    # Bash reads a script while it runs. Ending in here keeps an update of the file from
    # reaching a lock that is up.
    exit
}

main "$@"

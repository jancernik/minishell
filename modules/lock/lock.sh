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
    { read -r pid <"$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.lock"; } 2>/dev/null || return 1
    kill -0 "$pid" 2>/dev/null
}

# Stops letting a new lock replace this one. It stays due until Hyprland has taken it.
end_takeover() {
    [ -e "$RUNTIME_DIRECTORY/takeover" ] || return 0
    allow_takeover false && rm -f "$RUNTIME_DIRECTORY/takeover"
}

# Another lock screen that runs could still open the session after it was replaced.
other_locker() {
    pgrep -u "$(id -u)" -x 'hyprlock|gtklock|swaylock|waylock' >/dev/null
}

unit_state() {
    systemctl --user show -P ActiveState "$unit" 2>/dev/null
}

start_unit() {
    local name variables=()
    for name in PATH LANG LC_TIME WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE \
        XDG_{RUNTIME_DIR,CONFIG_HOME,STATE_HOME}; do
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
    # Long enough for the three starts that the service makes.
    local started=0 tries=0 idle=0 open=0 deadline
    command -v qs >/dev/null || fail "Quickshell is not installed."
    # Without these rules no password could ever open the lock.
    [ -f /etc/pam.d/system-auth ] || fail "/etc/pam.d/system-auth is missing."
    # Two calls at once would stop or restart each other's service.
    exec 9>"$XDG_RUNTIME_DIR/$unit.call"
    flock -w 45 9
    deadline=$((SECONDS + 40))
    if [ "$(unit_state)" = failed ]; then
        systemctl --user reset-failed "$unit" 2>/dev/null
    fi
    while [ "$SECONDS" -lt "$deadline" ]; do
        case "$(unit_state)" in
            # The service of a lock that was just opened may still be ending.
            active)
                case "$(session_locked)" in
                    true) return 0 ;;
                    # One that does not end has lost the session to another lock.
                    false) open=$((open + 1)) ;;
                esac
                if [ "$open" -ge 30 ]; then
                    systemctl --user stop "$unit"
                    open=0
                fi
                ;;
            activating | deactivating | reloading) ;;
            *)
                if [ "$started" -eq 0 ]; then
                    other_locker && [ "$(session_locked)" = true ] && return 0
                    # systemd refuses the name for a moment after an earlier service ended.
                    start_unit 2>/dev/null && started=1
                    tries=$((tries + 1))
                    [ "$tries" -ge 20 ] && break
                else
                    # It shows up a moment after it was asked for, or it has ended.
                    idle=$((idle + 1))
                    [ "$idle" -ge 30 ] && break
                fi
                ;;
        esac
        sleep 0.03
    done
    # The session is closed, and a service that is there goes on trying to cover it.
    if [ "$(session_locked)" = true ]; then
        [[ "$(unit_state)" =~ ^(active|activating|deactivating)$ ]] && return 0
        echo "minishell lock: the session is locked, but no lock screen could be started" >&2
        exit 1
    fi
    fail "The lock screen did not start. See: journalctl --user -u $unit"
}

# Starts the lock after Hyprland came back locked from a crash, where nothing covers the
# screens or takes a password yet.
resume() {
    [ "$(session_locked)" = true ] || return 0
    [ "$(unit_state)" = active ] || lock
}

# Ends the service for good.
finish() {
    end_takeover
    exit "$1"
}

# One life of the lock program, inside the service.
run() {
    local state="$RUNTIME_DIRECTORY" tries=0 locked
    [ -e "$state/tries" ] && read -r tries <"$state/tries"
    if [ "$(session_locked)" = false ]; then
        # Somebody opened the session in another way while the lock was being replaced.
        [ -e "$state/covered" ] && finish "$done_code"
        # Programs that hang are ended by systemd and do not reach the end of this function.
        [ "$tries" -ge 3 ] && finish "$gave_up_code"
    fi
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
        [ -z "$locked" ] && ! compositor_running && exit "$done_code"
        sleep 0.1
    done
    [ "$locked" = false ] || exit 1
    [ -e "$state/covered" ] && finish "$done_code"
    # It never locked anything, and trying forever would lock a session in use later on.
    [ "$tries" -ge 2 ] && finish "$gave_up_code"
    exit 1
}

# The lock program calls this once every monitor is covered.
covered() {
    # Comes first, because the password can already be right while the rest runs.
    touch "$RUNTIME_DIRECTORY/covered"
    end_takeover
    systemd-notify --ready
}

# The lock program calls this while it runs, and ends when this fails: the session was
# opened by something else, which Hyprland does not tell the program.
alive() {
    [ "$(session_locked)" = false ] && exit 1
    end_takeover
    systemd-notify WATCHDOG=1 || true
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

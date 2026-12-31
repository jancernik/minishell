#!/usr/bin/env bash
set -euo pipefail

# Rendering defaults live in shell.qml pragmas, so every launcher gets them.
# With QSG_RHI_BACKEND=vulkan, also set QS_DISABLE_DMABUF=1: on NVIDIA,
# releasing a screen capture imported as a dmabuf can stall a Vulkan shell
# for over ten seconds after a blurred modal closes.

shell_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
restart=false

# Debug builds reveal the debug settings section, where status values can
# be mocked. MINISHELL_DEBUG=1 works too; the flag is just shorthand.
# --restart replaces a running instance of this shell.
while [ $# -gt 0 ]; do
    case "$1" in
        --debug) export MINISHELL_DEBUG=1 ;;
        --restart) restart=true ;;
        *) break ;;
    esac
    shift
done

running_pid() {
    timeout 2 qs list -p "$shell_dir" --json 2>/dev/null | sed -n 's/.*"pid": *\([0-9][0-9]*\).*/\1/p' | head -n 1
}

# Waits up to $1 tenths of a second for process $2 to exit.
wait_exit() {
    local tries=$1
    while kill -0 "$2" 2>/dev/null; do
        [ "$tries" -le 0 ] && return 1
        tries=$((tries - 1))
        sleep 0.1
    done
}

# A running instance first gets the chance to quit on its own, so it can
# release its surfaces and the notification server. Signals are a fallback
# for one that does not respond.
if $restart; then
    pid="$(running_pid)"
    if [ -n "$pid" ]; then
        timeout 3 qs kill -p "$shell_dir" >/dev/null 2>&1 || true
        if ! wait_exit 50 "$pid"; then
            kill -TERM "$pid" 2>/dev/null || true
            wait_exit 20 "$pid" || kill -KILL "$pid" 2>/dev/null || true
            wait_exit 20 "$pid" || true
        fi
    fi
fi

# Where optional modules put their compiled parts, once one that is on has built them.
for native in "$shell_dir"/modules/*/native; do
    # Qt ignores a folder that is missing when the shell starts.
    mkdir -p "$native/modules"
    export QML_IMPORT_PATH="$native/modules${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
done

# A memory limit of its own keeps a runaway shell from taking the session with it.
# The shell uses less than 1 GiB. Memory of the graphics driver is not counted.
limit=()
if command -v systemd-run >/dev/null && [ -S "${XDG_RUNTIME_DIR:-}/systemd/private" ]; then
    limit=(systemd-run --user --scope --quiet --collect --slice-inherit -p MemoryMax=6G -p MemorySwapMax=0 --)
fi

exec "${limit[@]}" qs --no-duplicate -p "$shell_dir" "$@"

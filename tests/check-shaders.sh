#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
qsb_bin="$(command -v qsb 2>/dev/null || true)"
if [[ -z "$qsb_bin" && -x /usr/lib/qt6/bin/qsb ]]; then
    qsb_bin=/usr/lib/qt6/bin/qsb
fi
if [[ -z "$qsb_bin" || ! -x "$qsb_bin" ]]; then
    echo "qsb not found" >&2
    exit 1
fi

status=0
for source in "$repo_dir"/shaders/*.frag; do
    baked="$source.qsb"
    output="$(mktemp)"
    trap 'rm -f "$output"' EXIT
    (
        cd -- "$(dirname -- "$source")"
        "$qsb_bin" --glsl "100es,120,150" --hlsl 50 --msl 12 \
            -o "$output" "$(basename -- "$source")"
    )
    if ! cmp -s "$output" "$baked"; then
        echo "stale baked shader: ${baked#"$repo_dir"/}" >&2
        status=1
    fi
    rm -f "$output"
    trap - EXIT
done
exit "$status"

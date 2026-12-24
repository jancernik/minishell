#!/usr/bin/env bash
# Qt cannot load GLSL directly, so ShaderEffect needs the baked .qsb next to it.
# Run after editing any .frag here and commit the result.
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

qsb_bin="$(command -v qsb 2>/dev/null || echo /usr/lib/qt6/bin/qsb)"
if ! [ -x "$qsb_bin" ]; then
    echo "qsb not found (looked on PATH and at /usr/lib/qt6/bin/qsb)" >&2
    exit 1
fi

for source in *.frag; do
    "$qsb_bin" --glsl "100es,120,150" --hlsl 50 --msl 12 \
        -o "${source}.qsb" "${source}"
    echo "baked ${source}.qsb"
done

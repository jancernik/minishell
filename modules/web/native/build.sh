#!/usr/bin/env bash
# Builds the MinishellWebHost QML module against the installed Qt. It uses Qt's private
# interfaces, so it has to be built again after an update of Qt. With --if-needed it does
# nothing while the module fits the sources and the installed Qt.
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/webhost"
gen=../build
module=../modules/MinishellWebHost
libraries=(Qt6WaylandCompositor Qt6Quick Qt6Qml Qt6Gui wayland-server wayland-client xkbcommon)
qt=/usr/include/qt6
version="$(pkg-config --modversion Qt6WaylandCompositor)"
tools=/usr/lib/qt6
protocols=/usr/share/wayland-protocols

stamp="$version $(cat ../build.sh -- *.h *.cpp qmldir plugins.qmltypes | sha256sum | cut -d ' ' -f 1)"
fits() { [[ "$(cat "$module/built-for" 2>/dev/null)" == "$stamp" ]]; }
if [[ "${1:-}" == --if-needed ]] && fits; then
    exit 0
fi

mkdir -p "$gen" "$module"
# Two shells can start at once, or one again while its first build still runs.
exec 9>"$gen/lock"
flock 9
if [[ "${1:-}" == --if-needed ]] && fits; then
    exit 0
fi
rm -f "$module/built-for"
read -ra flags <<<"$(pkg-config --cflags "${libraries[@]}")"
read -ra links <<<"$(pkg-config --libs "${libraries[@]}")"
flags+=(-I. "-I$gen")
for name in QtCore QtGui QtQml QtQuick QtWaylandCompositor QtWaylandGlobal; do
    flags+=("-I$qt/$name" "-I$qt/$name/$version" "-I$qt/$name/$version/$name")
done

objects=()
sources=()
extensions=(
    staging/cursor-shape/cursor-shape-v1
    staging/fractional-scale/fractional-scale-v1
    staging/xdg-activation/xdg-activation-v1
    unstable/tablet/tablet-unstable-v2
)
for path in "${extensions[@]}"; do
    name="$(basename "$path")"
    "$tools/qtwaylandscanner" server-header "$protocols/$path.xml" >"$gen/qwayland-server-$name.h"
    "$tools/qtwaylandscanner" server-code "$protocols/$path.xml" >"$gen/qwayland-server-$name.cpp"
    wayland-scanner server-header "$protocols/$path.xml" "$gen/wayland-$name-server-protocol.h"
    wayland-scanner private-code "$protocols/$path.xml" "$gen/$name.c"
    gcc -c -fPIC -O2 "$gen/$name.c" -o "$gen/$name.o"
    objects+=("$gen/$name.o")
    [[ "$name" == tablet* ]] || sources+=("$gen/qwayland-server-$name.cpp")
done

"$tools/moc" "${flags[@]}" webhost.cpp -o "$gen/webhost.moc"
"$tools/moc" "${flags[@]}" pointer.h -o "$gen/moc_pointer.cpp"

# Qt has no public way to replace the parts of its seat, hence -fno-access-control. The
# library appears under its name only when it is complete.
g++ -shared -Wl,-z,defs -fPIC -std=c++20 -O2 -Wall -fno-access-control "${flags[@]}" webhost.cpp -include pointer.h \
    "$gen/moc_pointer.cpp" "${sources[@]}" "${objects[@]}" -o "$module/new.so" "${links[@]}"
mv "$module/new.so" "$module/libminishellwebhost.so"
cp qmldir plugins.qmltypes "$module"
echo "$stamp" >"$module/built-for"
echo "built $(realpath "$module") for Qt $version"

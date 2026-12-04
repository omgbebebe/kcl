#!/usr/bin/env bash
# Copyright The KCL Authors. All rights reserved.
#
# Build .deb packages for the KCL CLI and the KCL language server from
# the artifacts staged by scripts/build.sh in _build/dist/linux/core.
#
# Usage: scripts/deb.sh [version]
#        version can also be set via the environment, otherwise the
#        version is read from the workspace Cargo.toml.

set -e

cd "$(dirname "$0")/.."

getSystemInfo() {
    arch=$(uname -m)
    case $arch in
        armv7*) arch="armhf";;
        aarch64) arch="arm64";;
        x86_64) arch="amd64";;
    esac
}

getSystemInfo

if [ -z "$version" ]; then
    version=$1
fi
if [ -z "$version" ]; then
    version=$(grep -m1 '^version' Cargo.toml | sed 's/^version *= *"\(.*\)"/\1/')
fi

install_dir="_build/dist/linux/core"
deb_dir="_build/deb"
maintainer="The KCL Authors <info@kcl-lang.io>"

for f in libkcl kcl-language-server libkcl.so; do
    if [ ! -f "$install_dir/$f" ]; then
        echo "[error] $install_dir/$f not found, run 'make build' first"
        exit 1
    fi
done

# build_deb <package> <description> [<src>:<dst>]...
build_deb() {
    local pkg=$1 desc=$2
    shift 2
    local root="$deb_dir/$pkg"
    local tmp="$deb_dir/.ar-$pkg"
    local out="$deb_dir/${pkg}_${version}_${arch}.deb"

    rm -rf "$root" "$tmp"
    mkdir -p "$root/DEBIAN" "$tmp"

    cat > "$root/DEBIAN/control" <<EOF
Package: $pkg
Version: $version
Section: devel
Priority: optional
Architecture: $arch
Maintainer: $maintainer
Description: $desc
EOF

    local mapping src dst
    for mapping in "$@"; do
        src="${mapping%%:*}"
        dst="${mapping#*:}"
        mkdir -p "$root$(dirname "$dst")"
        cp "$src" "$root$dst"
        chmod 755 "$root$dst"
    done

    rm -f "$out"
    echo "2.0" > "$tmp/debian-binary"
    tar --owner=0 --group=0 -czf "$tmp/control.tar.gz" -C "$root/DEBIAN" ./control
    tar --owner=0 --group=0 -czf "$tmp/data.tar.gz" -C "$root" --exclude=DEBIAN .
    ar rcs "$out" "$tmp/debian-binary" "$tmp/control.tar.gz" "$tmp/data.tar.gz"
    rm -rf "$tmp"

    echo "[info] created $out"
}

build_deb "kcl" "KCL programming language CLI and runtime library" \
    "$install_dir/libkcl:/usr/bin/kcl" \
    "$install_dir/libkcl.so:/usr/lib/libkcl.so"

build_deb "kcl-language-server" "KCL language server (LSP)" \
    "$install_dir/kcl-language-server:/usr/bin/kcl-language-server"

# Print the summary.
echo "================ Summary ================"
ls -l "$deb_dir"/*.deb

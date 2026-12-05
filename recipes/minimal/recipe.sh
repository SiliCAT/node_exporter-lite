#!/bin/sh
set -eu

# Called from the repository root inside the common build container.
out=${1:?output directory required}
mkdir -p "$out"

case "${TARGET_ARCH:-native}" in
    native|amd64|arm64)
        set -- --gcc.exe:musl-gcc --gcc.linkerexe:musl-gcc
        cflags="-flto"
        lflags="-flto -static -s"
        ;;
    armv5)
        cross_gcc=$(cat /opt/armv5/compiler-path)
        test -x "$cross_gcc"
        set -- --os:linux --cpu:arm --listCmd:on --nimcache:/tmp/nim-armv5 \
            --gcc.exe:"$cross_gcc" \
            --gcc.linkerexe:"$cross_gcc" \
            --arm.linux.gcc.exe:"$cross_gcc" \
            --arm.linux.gcc.linkerexe:"$cross_gcc"
        cflags="-march=armv5te -marm -mfloat-abi=soft -flto"
        lflags="-march=armv5te -marm -mfloat-abi=soft -flto -static -s -Wl,-Map,$out/armv5-link.map"
        ;;
    *) echo "Unsupported target: $TARGET_ARCH" >&2; exit 1 ;;
esac

nim c \
    -d:release \
    "$@" \
    --mm:arc \
    --opt:speed \
    --define:lto \
    --passC:"$cflags" \
    --passL:"$lflags" \
    --out:"$out/node_exporter" \
    recipes/minimal/main.nim

if [ "${TARGET_ARCH:-native}" = armv5 ]; then
    sh toolchains/armv5-diagnose.sh "$cross_gcc" /tmp/nim-armv5 "$out"
fi

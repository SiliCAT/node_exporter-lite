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
        set -- --os:linux --cpu:arm --nimcache:/tmp/nim-armv5 \
            --gcc.exe:"$cross_gcc" \
            --gcc.linkerexe:"$cross_gcc" \
            --arm.linux.gcc.exe:"$cross_gcc" \
            --arm.linux.gcc.linkerexe:"$cross_gcc"
        cflags="-march=armv5te -marm -mfloat-abi=soft -flto"
        lflags="-march=armv5te -marm -mfloat-abi=soft -flto -static -s -Wl,-Map,/tmp/armv5-link.map"
        case "${ARMV5_DIAGNOSTICS:-0}" in
            0) ;;
            1) set -- "$@" --listCmd:on ;;
            *) echo "ARMV5_DIAGNOSTICS must be 0 or 1" >&2; exit 1 ;;
        esac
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
    diagnose=${ARMV5_DIAGNOSTICS:-0}
    if ! sh toolchains/armv5-admit.sh /tmp/nim-armv5 /tmp/armv5-link.map "$out/node_exporter" \
            > "$out/armv5-admission.log" 2>&1; then
        # Preserve the compiled candidate. check.sh must reject missing proof.
        diagnose=1
    fi
    cat "$out/armv5-admission.log"
    if [ "$diagnose" = 1 ]; then
        cp /tmp/armv5-link.map "$out/armv5-link.map"
        sh toolchains/armv5-diagnose.sh "$cross_gcc" /tmp/nim-armv5 "$out"
    fi
fi

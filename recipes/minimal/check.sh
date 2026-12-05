#!/bin/sh
# T01 only: inspect the compiled ELF without executing target code.
set -eu
binary=${1:?binary path required}
arch=${2:?target architecture required}
export LC_ALL=C

test -f "$binary"
test -s "$binary"
test -x "$binary"
case "$arch" in
    amd64) expected='Advanced Micro Devices X86-64' ;;
    arm64) expected='AArch64' ;;
    *) echo "Unsupported architecture: $arch" >&2; exit 1 ;;
esac

echo "[T01] ELF header"
header=$(readelf -h "$binary")
printf '%s\n' "$header"
printf '%s\n' "$header" | grep -Eq 'Class:[[:space:]]+ELF64'
printf '%s\n' "$header" | grep -Eq 'Data:.*little endian'
printf '%s\n' "$header" | grep -Eq "Machine:[[:space:]]+$expected[[:space:]]*$"
printf '%s\n' "$header" | grep -Eq 'Type:[[:space:]]+(EXEC|DYN)'

echo "[T01] Program headers"
program=$(readelf -lW "$binary")
printf '%s\n' "$program"
if printf '%s\n' "$program" | grep -Eq '^[[:space:]]*INTERP[[:space:]]'; then
    echo "Unexpected dynamic interpreter" >&2; exit 1
fi

echo "[T01] Dynamic dependencies"
dynamic=$(readelf -dW "$binary")
printf '%s\n' "$dynamic"
if printf '%s\n' "$dynamic" | grep -Fq '(NEEDED)'; then
    echo "Unexpected shared library dependency" >&2; exit 1
fi

wc -c "$binary"
echo "[PASS] T01: $arch ELF64, no interpreter or DT_NEEDED"

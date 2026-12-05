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
    amd64) expected='Advanced Micro Devices X86-64'; elf_class=ELF64 ;;
    arm64) expected='AArch64'; elf_class=ELF64 ;;
    armv5) expected='ARM'; elf_class=ELF32 ;;
    *) echo "Unsupported architecture: $arch" >&2; exit 1 ;;
esac

echo "[T01] ELF header"
header=$(readelf -h "$binary")
printf '%s\n' "$header"
printf '%s\n' "$header" | grep -Eq "Class:[[:space:]]+$elf_class[[:space:]]*$"
printf '%s\n' "$header" | grep -Eq 'Data:.*little endian'
printf '%s\n' "$header" | grep -Eq "Machine:[[:space:]]+$expected[[:space:]]*$"
printf '%s\n' "$header" | grep -Eq 'Type:[[:space:]]+(EXEC|DYN)'

attr_failed=0
if [ "$arch" = armv5 ]; then
    echo "[T01.ARMv5] EABI and floating-point ABI"
    printf '%s\n' "$header" | grep -Eq 'Flags:.*Version5 EABI'
    printf '%s\n' "$header" | grep -Eq 'Flags:.*soft-float ABI'

    echo "[T01.ARMv5] ARM build attributes"
    attrs=$(readelf -A "$binary")
    printf '%s\n' "$attrs"
    proof="$(dirname "$binary")/armv5-admission.log"
    digest=$(sha256sum "$binary" | cut -d ' ' -f 1)
    if [ -f "$proof" ]; then cat "$proof"; fi
    if ! printf '%s\n' "$attrs" | grep -Eq 'Tag_CPU_arch:[[:space:]]+v5TEJ[[:space:]]*$' ||
       ! printf '%s\n' "$attrs" | grep -Eq 'Tag_THUMB_ISA_use:[[:space:]]+Thumb-2[[:space:]]*$' ||
       [ ! -f "$proof" ] ||
       ! grep -Fxq 'Toolchain: armv5-eabi--musl--stable-2025.08-1.tar.xz 8cdb4ad70c6b5a66427fa3315fe3ddde1c19c90232674dec59045e04d2a36cf1' "$proof" ||
       ! grep -Fxq "Binary SHA256: $digest" "$proof" ||
       ! grep -Fxq '[PASS] ARMv5 reviewed toolchain exception' "$proof"; then
        echo "[FAIL] ARMv5 reviewed exception proof absent or inconsistent" >&2
        attr_failed=1
    fi
    if printf '%s\n' "$attrs" | grep -Eq 'Tag_ABI_VFP_args:.*VFP registers|Tag_FP_arch:|Tag_Advanced_SIMD_arch:'; then
        echo "[FAIL] Unexpected hardware floating-point attributes" >&2
        attr_failed=1
    fi
fi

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
if [ "$attr_failed" -ne 0 ]; then
    echo "[FAIL] T01.ARMv5: candidate not admitted" >&2
    exit 1
fi
echo "[PASS] T01: $arch $elf_class, no interpreter or DT_NEEDED"

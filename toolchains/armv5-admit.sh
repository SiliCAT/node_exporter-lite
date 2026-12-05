#!/bin/sh
# Narrow exception for the audited, checksum-pinned Bootlin ARMv5 toolchain.
# Always check generated objects and linked-input provenance; no full archive dump.
set -eu
export LC_ALL=C
cache=${1:?Nim cache required}
map=${2:?link map required}
binary=${3:?binary required}
id='armv5-eabi--musl--stable-2025.08-1.tar.xz 8cdb4ad70c6b5a66427fa3315fe3ddde1c19c90232674dec59045e04d2a36cf1'
fail() { echo "[FAIL] $*" >&2; exit 1; }
[ "$(cat /opt/armv5/toolchain-id)" = "$id" ] || fail "Unreviewed toolchain"
printf 'Toolchain: %s\n' "$id"
count=0
for obj in "$cache"/*.o; do
    [ -f "$obj" ] || continue
    attrs=$(readelf -A "$obj")
    printf '%s\n' "$attrs" | grep -Eq 'Tag_CPU_arch:[[:space:]]+v5TE[[:space:]]*$' || fail "$obj: CPU architecture"
    if printf '%s\n' "$attrs" | grep -Eq 'Tag_THUMB_ISA_use:.*Thumb-2|Tag_ABI_VFP_args:.*VFP registers|Tag_FP_arch:|Tag_Advanced_SIMD_arch:'; then
        fail "$obj: unexpected ISA or floating-point attribute"
    fi
    count=$((count+1))
done
[ "$count" -gt 0 ] || fail "No generated objects"
printf 'Generated ARMv5TE objects: %s\n' "$count"

# Only the startup objects and archives reviewed in the reference link are
# allowed. The compiler-generated LTO temporaries are covered by the fixed
# toolchain, checked source objects, and final attributes.
inputs=$(sed -n 's/^LOAD //p' "$map")
[ -n "$inputs" ] || fail "Empty link-input list"
# Avoid glob expansion when iterating the linker's one-path-per-line output.
set -f
old_ifs=$IFS
IFS='
'
for input in $inputs; do
    case "$input" in
        "$cache"/*.o|/tmp/*.ltrans*.ltrans.o|'linker stubs') ;;
        /opt/armv5/*)
            resolved=$(readlink -f "$input")
            case "$resolved" in
                /opt/armv5/arm-buildroot-linux-musleabi/sysroot/lib/crt1.o|\
                /opt/armv5/arm-buildroot-linux-musleabi/sysroot/lib/crti.o|\
                /opt/armv5/arm-buildroot-linux-musleabi/sysroot/lib/crtn.o|\
                /opt/armv5/arm-buildroot-linux-musleabi/sysroot/lib/libc.a|\
                /opt/armv5/arm-buildroot-linux-musleabi/sysroot/lib/libm.a|\
                /opt/armv5/arm-buildroot-linux-musleabi/sysroot/lib/librt.a|\
                /opt/armv5/arm-buildroot-linux-musleabi/sysroot/lib/libdl.a|\
                /opt/armv5/arm-buildroot-linux-musleabi/sysroot/lib/libpthread.a|\
                /opt/armv5/lib/gcc/arm-buildroot-linux-musleabi/14.3.0/crtbeginT.o|\
                /opt/armv5/lib/gcc/arm-buildroot-linux-musleabi/14.3.0/crtend.o|\
                /opt/armv5/lib/gcc/arm-buildroot-linux-musleabi/14.3.0/libgcc.a|\
                /opt/armv5/lib/gcc/arm-buildroot-linux-musleabi/14.3.0/libgcc_eh.a) ;;
                *) fail "Unreviewed toolchain input: $input -> $resolved" ;;
            esac ;;
        *) fail "Unreviewed link input: $input" ;;
    esac
done
IFS=$old_ifs
set +f
echo "Link inputs: reviewed set"

# The reference binary's only Thumb-2-tagged library member is musl's
# CPU-dispatched atomics implementation. Verify that exact member again.
libc=/opt/armv5/arm-buildroot-linux-musleabi/sysroot/lib/libc.a
grep -Fq "$libc(atomics.lo)" "$map" || fail "Reviewed musl atomics member absent"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ar p "$libc" atomics.lo > "$tmp/atomics.o"
attrs=$(readelf -A "$tmp/atomics.o")
printf '%s\n' "$attrs" | grep -Eq 'Tag_CPU_arch:[[:space:]]+v4T[[:space:]]*$' || fail "Changed atomics CPU attribute"
printf '%s\n' "$attrs" | grep -Eq 'Tag_THUMB_ISA_use:[[:space:]]+Thumb-2[[:space:]]*$' || fail "Changed atomics Thumb attribute"
if printf '%s\n' "$attrs" | grep -Eq 'Tag_ABI_VFP_args:.*VFP registers|Tag_FP_arch:|Tag_Advanced_SIMD_arch:'; then
    fail "Unexpected atomics floating-point attribute"
fi
echo "Exception: pinned CRT/libgcc/musl v5TEJ; musl libc.a(atomics.lo) v4T/Thumb-2"

attrs=$(readelf -A "$binary")
printf '%s\n' "$attrs" | grep -Eq 'Tag_CPU_arch:[[:space:]]+v5TEJ[[:space:]]*$' || fail "Unexpected final CPU attribute"
printf '%s\n' "$attrs" | grep -Eq 'Tag_THUMB_ISA_use:[[:space:]]+Thumb-2[[:space:]]*$' || fail "Unexpected final Thumb attribute"
if printf '%s\n' "$attrs" | grep -Eq 'Tag_ABI_VFP_args:.*VFP registers|Tag_FP_arch:|Tag_Advanced_SIMD_arch:'; then
    fail "Unexpected final floating-point attribute"
fi
printf 'Binary SHA256: %s\n' "$(sha256sum "$binary" | cut -d ' ' -f 1)"
echo "[PASS] ARMv5 reviewed toolchain exception"

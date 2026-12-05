#!/bin/sh
# Read-only diagnostic: attribute origins and selected link inputs.
set -eu
export LC_ALL=C
gcc=${1:?cross compiler required}
cache=${2:?Nim cache required}
out=${3:?output directory required}
{
    echo "=== Toolchain ==="
    "$gcc" -dumpmachine
    "$gcc" --version
    "$gcc" -march=armv5te -marm -mfloat-abi=soft -Q --help=target
    echo "=== Final ELF attributes ==="
    readelf -A "$out/node_exporter"
    echo "=== Compiler-generated objects ==="
    for obj in "$cache"/*.o; do
        [ -f "$obj" ] || continue
        printf '\nObject: %s\n' "$obj"
        readelf -A "$obj"
    done
    echo "=== Toolchain startup objects and archives ==="
    for name in crt1.o crti.o crtn.o crtbeginT.o crtend.o libgcc.a libgcc_eh.a libc.a libm.a librt.a libpthread.a libdl.a libatomic.a; do
        path=$("$gcc" -march=armv5te -marm -mfloat-abi=soft -print-file-name="$name")
        printf '\nInput: %s -> %s\n' "$name" "$path"
        if [ -f "$path" ]; then
            readelf -A "$path" || echo "Unable to read attributes: $path"
        else
            echo "Not found (may not be required)"
        fi
    done
} > "$out/armv5-attributes.log" 2>&1

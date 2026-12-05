#!/bin/sh
set -eu

# Called from the repository root inside the common build container.
out=${1:?output directory required}
mkdir -p "$out"

nim c \
    -d:release \
    --gcc.exe:musl-gcc \
    --gcc.linkerexe:musl-gcc \
    --mm:arc \
    --opt:speed \
    --define:lto \
    --passC:"-flto" \
    --passL:"-flto -static -s" \
    --out:"$out/node_exporter" \
    recipes/minimal/main.nim

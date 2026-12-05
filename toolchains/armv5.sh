#!/bin/sh
# Install a pinned x86_64-hosted ARMv5TE soft-float musl toolchain.
set -eu

archive=armv5-eabi--musl--stable-2025.08-1.tar.xz
sha256=8cdb4ad70c6b5a66427fa3315fe3ddde1c19c90232674dec59045e04d2a36cf1
base=https://toolchains.bootlin.com/downloads/releases/toolchains/armv5-eabi/tarballs
prefix=/opt/armv5

test "$(uname -m)" = x86_64
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl --fail --location --retry 3 --output "$tmp/$archive" "$base/$archive"
printf '%s  %s\n' "$sha256" "$tmp/$archive" | sha256sum -c -
mkdir -p "$prefix"
tar -xJf "$tmp/$archive" --strip-components=1 -C "$prefix"

gcc=
for candidate in "$prefix/bin/arm-linux-gcc" "$prefix"/bin/*-linux-musleabi-gcc; do
    if [ -x "$candidate" ]; then
        gcc=$candidate
        break
    fi
done
test -n "$gcc"
case "$("$gcc" -dumpmachine)" in
    arm*linux*musleabi) ;;
    *) echo "Unexpected cross compiler target" >&2; exit 1 ;;
esac
"$gcc" --version
"$gcc" -dumpmachine
printf '%s\n' "$gcc" > "$prefix/compiler-path"
printf '%s %s\n' "$archive" "$sha256" > "$prefix/toolchain-id"

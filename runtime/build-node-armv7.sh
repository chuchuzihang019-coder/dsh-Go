#!/usr/bin/env bash
# Cross-compile Node.js for armv7l (linux-gnueabihf) on an x86_64 Linux host.
# Output: runtime/.cache/node/v<NODE_VERSION>/node-v<NODE_VERSION>-linux-armv7l.tar.xz
set -euo pipefail

NODE_VERSION="${NODE_VERSION:-24.22.3}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$ROOT/runtime/.cache/node/v$NODE_VERSION"
OUT="$OUT_DIR/node-v$NODE_VERSION-linux-armv7l.tar.xz"
if [[ -f "$OUT" ]]; then echo "already built: $OUT"; exit 0; fi

WORK="${RUNNER_TEMP:-/tmp}/node-armv7-build"
mkdir -p "$WORK" "$OUT_DIR"
cd "$WORK"
if [[ ! -f "node-v$NODE_VERSION.tar.xz" ]]; then
  curl -fL --retry 3 -o "node-v$NODE_VERSION.tar.xz" "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION.tar.xz"
fi
rm -rf "node-v$NODE_VERSION" install stage
tar -xJf "node-v$NODE_VERSION.tar.xz"

# Ubuntu 24.04 runner (gcc 13) keeps the armv7 Node on glibc 2.39, matching the
# noble armhf rootfs. Host tools are built as ia32 (-m32) because V8 only allows
# an arm target from an arm or ia32 host.
export CC="clang-20 --target=arm-linux-gnueabihf -U__ILP32__"
export CXX="clang++-20 --target=arm-linux-gnueabihf -U__ILP32__"
export AR=arm-linux-gnueabihf-ar
export RANLIB=arm-linux-gnueabihf-ranlib
export LINK="clang++-20 --target=arm-linux-gnueabihf -U__ILP32__"
export CC_host="clang-20 -m32"
export CXX_host="clang++-20 -m32"
export AR_host=ar
export RANLIB_host=ranlib
export LINK_host="clang++-20 -m32"

cd "node-v$NODE_VERSION"
./configure --dest-cpu=arm --dest-os=linux --cross-compiling   --with-arm-float-abi=hard --with-arm-fpu=vfpv3-d16 --prefix=/usr/local
make -j"$(nproc)"
make install DESTDIR="$WORK/install"

STAGE="$WORK/stage/node-v$NODE_VERSION-linux-armv7l"
mkdir -p "$STAGE"
cp -a "$WORK/install/usr/local/." "$STAGE/"
cp LICENSE "$STAGE/LICENSE"
file "$STAGE/bin/node"
tar -cJf "$OUT" -C "$WORK/stage" "node-v$NODE_VERSION-linux-armv7l"
ls -la "$OUT"

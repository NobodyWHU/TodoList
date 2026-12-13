#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

mkdir -p /tmp/swift-cache/clang /tmp/swift-cache/swiftpm
export CLANG_MODULE_CACHE_PATH=/tmp/swift-cache/clang
export SWIFTPM_MODULECACHE_OVERRIDE=/tmp/swift-cache/clang
export TMPDIR=/tmp

DEV_DIR="$(xcode-select -p 2>/dev/null || true)"
CLT_FW="/Library/Developer/CommandLineTools/Library/Developer/Frameworks"
CLT_LIB="/Library/Developer/CommandLineTools/Library/Developer/usr/lib"

if [[ "$DEV_DIR" == *"/CommandLineTools"* && -d "$CLT_FW" ]]; then
  swift test \
    --disable-sandbox \
    --disable-xctest \
    --enable-swift-testing \
    --cache-path /tmp/swift-cache/swiftpm \
    --scratch-path "$ROOT_DIR/.build" \
    -Xswiftc -F -Xswiftc "$CLT_FW" \
    -Xlinker -F -Xlinker "$CLT_FW" \
    -Xlinker -rpath -Xlinker "$CLT_FW" \
    -Xlinker -rpath -Xlinker "$CLT_LIB"
else
  swift test \
    --disable-sandbox \
    --cache-path /tmp/swift-cache/swiftpm \
    --scratch-path "$ROOT_DIR/.build"
fi

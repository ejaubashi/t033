#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
toolchains_dir=${LAYER_TOOLCHAINS_DIR:-/workspace/toolchains}
if ! command -v swift >/dev/null 2>&1; then
    export PATH="$toolchains_dir/swift-6.2.1-RELEASE-ubuntu24.04/usr/bin:$PATH"
fi
if ! command -v swift >/dev/null 2>&1; then
    echo "Swift is required. On the Debian Cloud machine, run Scripts/bootstrap_linux.sh." >&2
    exit 1
fi

cache_dir=${LAYER_CACHE_DIR:-$repo_root/Packages/LayerKit/.build/toolcache}
mkdir -p "$cache_dir"/{clang,swiftpm,configuration,security}
export CLANG_MODULE_CACHE_PATH="$cache_dir/clang"
export SWIFTPM_MODULECACHE_OVERRIDE="$cache_dir/clang"
export XDG_CACHE_HOME="$cache_dir"

test_arguments=(
    test --package-path "$repo_root/Packages/LayerKit" --jobs "${LAYER_BUILD_JOBS:-4}"
    --cache-path "$cache_dir/swiftpm" --config-path "$cache_dir/configuration"
    --security-path "$cache_dir/security"
)
if [[ $(uname -s) == Linux && -f "$toolchains_dir/sysroot/usr/include/sqlite3.h" ]]; then
    export PKG_CONFIG_PATH="$toolchains_dir/sysroot/usr/lib/x86_64-linux-gnu/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
    export PKG_CONFIG_SYSROOT_DIR="$toolchains_dir/sysroot"
    test_arguments+=(-Xcc "-I$toolchains_dir/sysroot/usr/include" -Xlinker "-L$toolchains_dir/sysroot/usr/lib/x86_64-linux-gnu")
fi

swift "${test_arguments[@]}" "$@"

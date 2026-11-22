
#!/usr/bin/env bash

set -Eeuo pipefail

# Project configuration
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Applications/android/Sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"

NDK_VERSION="${ANDROID_NDK_VERSION:-27.0.12077973}"
export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/$NDK_VERSION"

TOOLCHAIN="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64"
SYSROOT="$TOOLCHAIN/sysroot"
BIN="$TOOLCHAIN/bin"

# Validate Android SDK and NDK
if [[ ! -d "$ANDROID_HOME" ]]; then
    echo "Error: Android SDK not found: $ANDROID_HOME" >&2
    exit 1
fi

if [[ ! -d "$TOOLCHAIN" ]]; then
    echo "Error: Android NDK toolchain not found: $TOOLCHAIN" >&2
    exit 1
fi

# Bindgen configuration
export BINDGEN_EXTRA_CLANG_ARGS_armv7_linux_androideabi="--sysroot=$SYSROOT -I$SYSROOT/usr/include/arm-linux-androideabi -I$SYSROOT/usr/include"

export BINDGEN_EXTRA_CLANG_ARGS_aarch64_linux_android="--sysroot=$SYSROOT -I$SYSROOT/usr/include/aarch64-linux-android -I$SYSROOT/usr/include"

# Rust Android linkers
export CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER="$BIN/armv7a-linux-androideabi21-clang"

export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$BIN/aarch64-linux-android21-clang"

export CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER="$BIN/x86_64-linux-android21-clang"

export CARGO_TARGET_I686_LINUX_ANDROID_LINKER="$BIN/i686-linux-android21-clang"

# Validate linkers
for linker in \
    "$CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER" \
    "$CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER" \
    "$CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER" \
    "$CARGO_TARGET_I686_LINUX_ANDROID_LINKER"
do
    if [[ ! -x "$linker" ]]; then
        echo "Error: Android linker not found or not executable: $linker" >&2
        exit 1
    fi
done

echo "======================================"
echo " KyouNime Android APK Build"
echo "======================================"
echo "Android SDK : $ANDROID_HOME"
echo "Android NDK : $ANDROID_NDK_HOME"
echo "Toolchain   : $TOOLCHAIN"
echo

flutter doctor -v

echo
echo "Starting APK build..."
echo

flutter build apk --split-per-abi "$@"

echo
echo "======================================"
echo " APK build completed"
echo "======================================"

find build/app/outputs/flutter-apk \
    -maxdepth 1 \
    -type f \
    -name '*.apk' \
    -exec ls -lh {} \;


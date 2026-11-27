#!/usr/bin/env bash
# Source this file to configure Android SDK/NDK variables for Cargo and bindgen.
# Supported hosts: Linux x86_64, macOS Intel, and macOS Apple Silicon (NDK uses darwin-x86_64 for both).

_kyounime_android_fail() {
    printf 'Android environment: %s\n' "$1" >&2
    return 1
}

_kyounime_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
_kyounime_uname="$(uname -s)"
_kyounime_arch="$(uname -m)"

case "$_kyounime_uname" in
    Linux)
        _kyounime_host_tag="linux-x86_64"
        ;;
    Darwin)
        case "$_kyounime_arch" in
            x86_64) _kyounime_host_tag="darwin-x86_64" ;;
            arm64)  _kyounime_host_tag="darwin-x86_64" ;;
            *) _kyounime_android_fail "Unsupported macOS architecture: $_kyounime_arch"; return 1 ;;
        esac
        ;;
    *)
        _kyounime_android_fail "Unsupported shell host: $_kyounime_uname. Use android-env.ps1 on Windows."
        return 1
        ;;
esac

if [[ -z "${ANDROID_HOME:-}" ]]; then
    if [[ -n "${ANDROID_SDK_ROOT:-}" ]]; then
        export ANDROID_HOME="$ANDROID_SDK_ROOT"
    elif [[ "$_kyounime_uname" == "Darwin" ]]; then
        export ANDROID_HOME="$HOME/Library/Android/sdk"
    else
        export ANDROID_HOME="$HOME/Android/Sdk"
    fi
fi
export ANDROID_SDK_ROOT="$ANDROID_HOME"

if [[ -n "${ANDROID_NDK_HOME:-}" ]]; then
    export ANDROID_NDK_VERSION="${ANDROID_NDK_VERSION:-$(basename "$ANDROID_NDK_HOME")}"
else
    _kyounime_ndk_version="${ANDROID_NDK_VERSION:-$(sed -n 's/^androidNdkVersion[[:space:]]*=[[:space:]]*//p' "$_kyounime_root/android/gradle.properties" | tail -n 1)}"
    if [[ -z "$_kyounime_ndk_version" ]]; then
        _kyounime_android_fail "Set ANDROID_NDK_VERSION or define androidNdkVersion in android/gradle.properties."
        return 1
    fi
    export ANDROID_NDK_VERSION="$_kyounime_ndk_version"
    export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/$ANDROID_NDK_VERSION"
fi

_kyounime_toolchain="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/$_kyounime_host_tag"
_kyounime_bin="$_kyounime_toolchain/bin"
_kyounime_sysroot="$_kyounime_toolchain/sysroot"

if [[ ! -d "$ANDROID_HOME" ]]; then
    _kyounime_android_fail "Android SDK not found: $ANDROID_HOME"
    return 1
fi
if [[ ! -d "$_kyounime_toolchain" ]]; then
    _kyounime_android_fail "NDK toolchain not found: $_kyounime_toolchain (NDK $ANDROID_NDK_VERSION)"
    return 1
fi

export BINDGEN_EXTRA_CLANG_ARGS_armv7_linux_androideabi="--sysroot=$_kyounime_sysroot -I$_kyounime_sysroot/usr/include/arm-linux-androideabi -I$_kyounime_sysroot/usr/include"
export BINDGEN_EXTRA_CLANG_ARGS_aarch64_linux_android="--sysroot=$_kyounime_sysroot -I$_kyounime_sysroot/usr/include/aarch64-linux-android -I$_kyounime_sysroot/usr/include"
export BINDGEN_EXTRA_CLANG_ARGS_x86_64_linux_android="--sysroot=$_kyounime_sysroot -I$_kyounime_sysroot/usr/include/x86_64-linux-android -I$_kyounime_sysroot/usr/include"
export BINDGEN_EXTRA_CLANG_ARGS_i686_linux_android="--sysroot=$_kyounime_sysroot -I$_kyounime_sysroot/usr/include/i686-linux-android -I$_kyounime_sysroot/usr/include"

export CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER="$_kyounime_bin/armv7a-linux-androideabi21-clang"
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$_kyounime_bin/aarch64-linux-android21-clang"
export CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER="$_kyounime_bin/x86_64-linux-android21-clang"
export CARGO_TARGET_I686_LINUX_ANDROID_LINKER="$_kyounime_bin/i686-linux-android21-clang"

for _kyounime_linker in \
    "$CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER" \
    "$CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER" \
    "$CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER" \
    "$CARGO_TARGET_I686_LINUX_ANDROID_LINKER"
do
    if [[ ! -x "$_kyounime_linker" ]]; then
        _kyounime_android_fail "Android linker is missing or not executable: $_kyounime_linker"
        return 1
    fi
done

printf 'Android SDK : %s\n' "$ANDROID_HOME"
printf 'Android NDK : %s\n' "$ANDROID_NDK_HOME"
printf 'NDK host    : %s\n' "$_kyounime_host_tag"
unset _kyounime_root _kyounime_uname _kyounime_arch _kyounime_host_tag
unset _kyounime_ndk_version _kyounime_toolchain _kyounime_bin _kyounime_sysroot _kyounime_linker

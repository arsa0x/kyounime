# Dot-source this script from PowerShell to configure Android SDK/NDK for Cargo.
# Example: . .\scripts\android-env.ps1

$ErrorActionPreference = "Stop"
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

if (-not $env:ANDROID_HOME) {
    if ($env:ANDROID_SDK_ROOT) {
        $env:ANDROID_HOME = $env:ANDROID_SDK_ROOT
    } else {
        $env:ANDROID_HOME = Join-Path $env:LOCALAPPDATA "Android\Sdk"
    }
}
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME

if ($env:ANDROID_NDK_HOME) {
    if (-not $env:ANDROID_NDK_VERSION) {
        $env:ANDROID_NDK_VERSION = Split-Path $env:ANDROID_NDK_HOME -Leaf
    }
} else {
    if (-not $env:ANDROID_NDK_VERSION) {
        $properties = Join-Path $repoRoot "android\gradle.properties"
        $match = Select-String -Path $properties -Pattern '^androidNdkVersion\s*=\s*(.+)$' | Select-Object -Last 1
        if (-not $match) {
            throw "Set ANDROID_NDK_VERSION or define androidNdkVersion in android/gradle.properties."
        }
        $env:ANDROID_NDK_VERSION = $match.Matches[0].Groups[1].Value.Trim()
    }
    $env:ANDROID_NDK_HOME = Join-Path $env:ANDROID_HOME "ndk\$env:ANDROID_NDK_VERSION"
}

$toolchain = Join-Path $env:ANDROID_NDK_HOME "toolchains\llvm\prebuilt\windows-x86_64"
$bin = Join-Path $toolchain "bin"
$sysroot = Join-Path $toolchain "sysroot"

if (-not (Test-Path $env:ANDROID_HOME -PathType Container)) {
    throw "Android SDK not found: $env:ANDROID_HOME"
}
if (-not (Test-Path $toolchain -PathType Container)) {
    throw "NDK toolchain not found: $toolchain (NDK $env:ANDROID_NDK_VERSION)"
}

$targets = @{
    ARMV7_LINUX_ANDROIDEABI = "armv7a-linux-androideabi21-clang.cmd"
    AARCH64_LINUX_ANDROID = "aarch64-linux-android21-clang.cmd"
    X86_64_LINUX_ANDROID = "x86_64-linux-android21-clang.cmd"
    I686_LINUX_ANDROID = "i686-linux-android21-clang.cmd"
}
foreach ($target in $targets.GetEnumerator()) {
    $linker = Join-Path $bin $target.Value
    if (-not (Test-Path $linker -PathType Leaf)) {
        throw "Android linker not found: $linker"
    }
    [Environment]::SetEnvironmentVariable("CARGO_TARGET_$($target.Key)_LINKER", $linker, "Process")
}

$env:BINDGEN_EXTRA_CLANG_ARGS_armv7_linux_androideabi = "--sysroot=$sysroot -I$sysroot/usr/include/arm-linux-androideabi -I$sysroot/usr/include"
$env:BINDGEN_EXTRA_CLANG_ARGS_aarch64_linux_android = "--sysroot=$sysroot -I$sysroot/usr/include/aarch64-linux-android -I$sysroot/usr/include"
$env:BINDGEN_EXTRA_CLANG_ARGS_x86_64_linux_android = "--sysroot=$sysroot -I$sysroot/usr/include/x86_64-linux-android -I$sysroot/usr/include"
$env:BINDGEN_EXTRA_CLANG_ARGS_i686_linux_android = "--sysroot=$sysroot -I$sysroot/usr/include/i686-linux-android -I$sysroot/usr/include"

Write-Host "Android SDK : $env:ANDROID_HOME"
Write-Host "Android NDK : $env:ANDROID_NDK_HOME"
Write-Host "NDK host    : windows-x86_64"

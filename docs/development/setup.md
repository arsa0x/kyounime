# Development setup

This guide covers the Flutter application and the Rust extension engine. Commands are written for a shell at the repository root unless a different directory is shown.

## Prerequisites

Install and configure:

- Flutter SDK compatible with the Dart SDK constraint in `pubspec.yaml`.
- Dart SDK (included with Flutter).
- Rust toolchain and Cargo.
- Git.
- Platform tooling for the target you intend to run (for example, Android SDK and Android NDK for Android builds).

Check the installed tools:

```sh
flutter --version
dart --version
rustc --version
cargo --version
flutter doctor -v
```

## Get the source

```sh
git clone https://github.com/arsa0x/kyounime.git
cd kyounime
```

Use the branch workflow in [Development workflow](workflow.md) before starting changes.

## Install Flutter dependencies

```sh
flutter pub get
```

## Run the Flutter application

```sh
flutter run
```

The application initializes the Rust extension service during startup. An empty or not-yet-populated extension directory is valid; install an extension package through the app to populate it.

## Run Rust tests

```sh
cd rust
cargo test
```

The extension development CLI is an optional Cargo feature. From `rust/`, the repository config provides the `cargo kyx` alias:

```sh
cargo kyx --help
cargo kyx check examples/otakudesu
cargo kyx run examples/otakudesu --capability ongoing
```

See the [CLI reference](../../rust/docs/cli.md) for all commands and options.

## Analyze and test Flutter

From the repository root:

```sh
dart format .
flutter analyze
flutter test
```

See [Testing guide](testing.md) for which checks to run for different changes.

## Android SDK and NDK setup

Android builds require the Android SDK and NDK. The repository pins the shared NDK version in `android/gradle.properties` under `androidNdkVersion`; Gradle and the Rust cross-compilation helpers use that same version by default.

Set `ANDROID_HOME` (or `ANDROID_SDK_ROOT`) if your SDK is not in the platform default location. The helpers support overriding the NDK with `ANDROID_NDK_VERSION`, or supplying a complete NDK path with `ANDROID_NDK_HOME`. Gradle selects the matching NDK version from the Android SDK; therefore, if `ANDROID_NDK_HOME` points outside the SDK, that same NDK version must also be installed under the SDK's `ndk/` directory for Gradle.

### Linux and macOS

From the repository root, source the environment helper in each shell session where you build or run the Android app:

```sh
source scripts/android-env.sh
flutter run
```

Then build an APK with:

```sh
./scripts/build-android-apk.sh
```

The shell helper detects Linux x86_64, macOS Intel, and macOS Apple Silicon NDK host toolchains. It configures Cargo linkers and bindgen sysroot arguments. Sourcing it is important: running it as a separate process would not export environment variables into the current shell.

### Windows (PowerShell)

Dot-source the environment helper in the PowerShell session where you build or run the Android app:

```powershell
. .\scripts\android-env.ps1
flutter run
```

Build an APK with:

```powershell
.\scripts\build-android-apk.ps1
```

The PowerShell helper configures the Windows NDK host toolchain, Cargo linkers, and bindgen sysroot arguments.

### Custom SDK or NDK locations

Linux/macOS:

```sh
export ANDROID_HOME="$HOME/Android/Sdk"
export ANDROID_NDK_VERSION="28.2.13676358"
source scripts/android-env.sh
```

Windows PowerShell:

```powershell
$env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk"
$env:ANDROID_NDK_VERSION = "28.2.13676358"
. .\scripts\android-env.ps1
```

If the NDK is installed outside the SDK's `ndk/<version>` directory, set `ANDROID_NDK_HOME` to its full path for Rust/bindgen. The directory name is used as the NDK version unless `ANDROID_NDK_VERSION` is also set; Gradle still requires that version to be installed in the SDK.

The Android APK helpers accept additional Flutter build arguments. For example:

```sh
./scripts/build-android-apk.sh --debug
```

## Rust / FRB integration note

The Flutter app depends on the local `rust_builder/` package and generated Dart bindings under `lib/src/rust/`. These files are part of the repository's Rust/Flutter integration.

The repository owner currently manages the Rust builder and FRB generation/synchronization workflow. Do not regenerate bindings, modify `rust_builder/`, or hand-edit generated bindings as part of ordinary feature work. If a task requires a Rust API signature or exposed type to change, first identify the required API change and coordinate the binding update with the owner.

A Rust implementation-only change may still require rebuilding the native Flutter application before the new Rust code is present in the app.

## Troubleshooting

- **Flutter cannot find the Rust library:** check the local Rust builder setup and use the repository's established native build workflow. Do not work around the issue by editing generated bindings.
- **The app reports an extension service initialization error:** inspect the original error and verify that the native Rust library was built for the current target.
- **The CLI works but the app fails:** compare the installed extension package and runtime path, then capture the app-side error. CLI success is useful evidence but does not prove that a previously installed app package has been updated.
- **Android build cannot find the NDK:** verify that the selected NDK version is installed under the configured SDK, or set `ANDROID_NDK_HOME` to its full path.
- **Cargo or bindgen cannot find Android headers/linkers:** source the platform helper again after changing SDK/NDK variables, then inspect the exported `CARGO_TARGET_*_LINKER` and `BINDGEN_EXTRA_CLANG_ARGS_*` values.

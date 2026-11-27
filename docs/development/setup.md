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

The Android helper script currently defaults to an SDK at `$HOME/Applications/android/Sdk` and NDK `27.0.12077973`. Override these through `ANDROID_HOME` and `ANDROID_NDK_VERSION` when your local installation differs. The script is Linux-oriented.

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

## Android APK

The repository includes a Linux-oriented helper script:

```sh
./scripts/build-android-apk.sh
```

It validates the configured Android SDK/NDK toolchain, runs `flutter doctor -v`, and invokes `flutter build apk --split-per-abi`. Additional Flutter build arguments can be passed to the script.

You can also use Flutter directly when your Android toolchain is configured:

```sh
flutter build apk --split-per-abi
```

## Rust / FRB integration note

The Flutter app depends on the local `rust_builder/` package and generated Dart bindings under `lib/src/rust/`. These files are part of the repository's Rust/Flutter integration.

The repository owner currently manages the Rust builder and FRB generation/synchronization workflow. Do not regenerate bindings, modify `rust_builder/`, or hand-edit generated bindings as part of ordinary feature work. If a task requires a Rust API signature or exposed type to change, first identify the required API change and coordinate the binding update with the owner.

A Rust implementation-only change may still require rebuilding the native Flutter application before the new Rust code is present in the app.

## Troubleshooting

- **Flutter cannot find the Rust library:** check the local Rust builder setup and use the repository's established native build workflow. Do not work around the issue by editing generated bindings.
- **The app reports an extension service initialization error:** inspect the original error and verify that the native Rust library was built for the current target.
- **The CLI works but the app fails:** compare the installed extension package and runtime path, then capture the app-side error. CLI success is useful evidence but does not prove that a previously installed app package has been updated.
- **Android build cannot find the NDK:** set `ANDROID_HOME` and `ANDROID_NDK_VERSION` to match the local SDK installation, then verify the required NDK toolchain is present.

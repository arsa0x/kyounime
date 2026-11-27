# Testing and verification

KyouNime has Dart unit/controller tests, Flutter widget tests, Rust tests, and the KYX extension CLI that can exercise the same extension runtime used by the app.

Run checks that cover the layers touched by your change. Do not report a check as passing unless it was actually executed.

## Common commands

From the repository root:

```sh
dart format .
flutter analyze
flutter test
```

For Rust changes:

```sh
cd rust
cargo test
```

When changing the extension CLI, also compile its optional binary explicitly:

```sh
cargo check --features cli --bin kyx
```

For extension implementation changes, from `rust/`:

```sh
cargo kyx check examples/otakudesu
cargo kyx run examples/otakudesu --capability ongoing
```

Use the exact capability name and arguments required by the extension. The KYX CLI options are documented in the [KYX CLI reference](../../rust/docs/cli.md).

## Test organization

### Dart tests

Tests are grouped by the feature or core service they cover:

- `test/core/extensions/` — extension failures, workspace behavior, serial mutation queue, and Playground service.
- `test/features/extensions/` — extension manager, content source, and content details controllers.
- `test/features/playground/` — Playground controller.
- `test/widget_test.dart` — application/widget-level test entry point.

Prefer controller/service tests with injected fake gateways for asynchronous state transitions. These tests should not require a real installed extension or network access.

### Integration tests

`integration_test/` contains tests that exercise behavior across the Flutter/native boundary. These may require a supported device or emulator and a correctly built Rust library.

### Rust tests

Rust unit and integration tests live alongside the Rust source and under `rust/tests/`. They cover the extension engine, package validation, runtime behavior, and API logic.

## What to test by change type

| Change | Minimum relevant verification |
| --- | --- |
| Pure Dart UI | `dart format .`, `flutter analyze`, relevant widget tests |
| Controller or gateway | `dart format .`, `flutter analyze`, focused controller/service tests, then `flutter test` |
| ExtensionService or Dart/Rust boundary | Dart tests plus Rust tests; verify the app/native build when the boundary or native library changes |
| Rust extension runtime / package handling | `cargo test`; run relevant KYX CLI checks against an example extension |
| Extension script or manifest | `cargo kyx check`, then run the changed capability and any dependent capabilities |
| Documentation only | Review links, paths, commands, and statements against current source; no code test is normally needed |

## Extension end-to-end checklist

For an extension change, test more than just whether the script loads:

1. Validate the manifest and declared exports.
2. Run each changed capability through KYX.
3. Check returned data against the API contract.
4. Build/package the extension using KYX when packaging behavior matters.
5. Install the package in the Flutter app.
6. Test the same capability in the app.
7. For HTTP changes, test both requests with options and requests without optional arguments.
8. For details/media, test the complete chain using IDs returned by the preceding operation (the episodes come with `details`).

A KYX CLI run does not update an already installed extension package in the app. Reinstall the newly packaged ZIP when validating script changes.

## Test design guidelines

- Test observable behavior and state transitions.
- Cover loading, success, empty results, errors, unsupported capabilities, and repeated/concurrent actions where relevant.
- Use fakes for gateways and external dependencies.
- Verify stale asynchronous responses cannot overwrite newer selections when the controller uses request versioning.
- Avoid tests that require external websites unless the test is explicitly an integration test and its network dependency is understood.

## Reporting results

When handing off work, include:

- Commands executed.
- Pass/fail result for each command.
- Tests or platforms not run.
- Manual verification steps completed.
- Known limitations or remaining risks.

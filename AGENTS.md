# KyouNime development instructions

These instructions apply to contributors and AI coding agents working in this repository. Read this file and the relevant pages in [docs/](docs/README.md) before changing code.

## Project boundaries

KyouNime consists of a Flutter application and a Rust extension engine:

- Flutter UI and application orchestration live in `lib/`.
- Rust extension runtime, package validation, manager, and CLI live in `rust/`.
- Generated Flutter Rust Bridge bindings live in `lib/src/rust/`.
- Rust build integration lives in `rust_builder/`.

The extension engine should remain independent of Flutter. Flutter-specific concerns belong in the Dart application layer, not in `rust/src/extension/`.

## Architecture rules

1. **Keep generated FRB calls behind a service or gateway.** Widgets and feature controllers must not call functions from generated `lib/src/rust/api/extensions.dart` directly. Use `ExtensionService` for the application boundary and feature-facing gateways such as `ContentGateway` where appropriate.
2. **Keep service layers framework-independent.** `ExtensionService` must not depend on Signals or go_router. Core services should expose operations and errors, not UI state or navigation.
3. **Use Signals for feature state.** Feature controllers own UI-facing state and use the `signals` package. Do not introduce another state-management system without an explicit architectural decision.
4. **Use go_router for navigation.** Route definitions belong in `lib/app/router.dart`; feature widgets should not create an independent navigation system.
5. **Keep extension contracts generic.** Flutter features must use declared capabilities and returned data. Do not hardcode behavior for a particular extension such as Otakudesu.
6. **Keep the Playground a developer tool.** It exercises the real extension runtime and is not the end-user extension browser or manager.
7. **Keep UI and business logic separated.** Put asynchronous operations and feature state in controllers/gateways/services rather than embedding them in large widgets.
8. **Split page widgets when they grow.** If a page contains more than three distinct widget subcomponents, move those subcomponents into separate files. One or two small local helpers are fine.

## Rust and FRB ownership boundary

The repository owner manages the Rust builder integration and FRB generation/synchronization workflow.

- Do not modify `rust_builder/` unless explicitly requested.
- Do not manually edit generated files under `lib/src/rust/` or `rust/src/frb_generated.rs`.
- Do not run or change the FRB generation/synchronization workflow unless explicitly requested.
- When a Rust API change requires regenerated bindings, document the required API change and coordinate with the repository owner before proceeding with dependent Dart changes.
- Ordinary Rust engine implementation under `rust/src/extension/` is separate from generated code, but changes there still require Rust tests and a compatible Flutter build.

## Branch and change workflow

- `main` is the integration branch.
- Small, isolated fixes and documentation corrections may be made directly on `main` when appropriate.
- New features, architectural changes, and other substantial work must use a dedicated branch created from the latest `main`.
- Prefer descriptive prefixes such as `feat/`, `fix/`, `refactor/`, and `docs/`.
- Keep each change focused. Do not mix unrelated refactors into a feature branch.
- Before merging, review the diff, run the relevant checks, and update documentation. Merge completed work back into `main`.

Do not assume that a branch should be merged automatically. The repository owner decides when the work is ready to integrate.

## Testing and quality

Run the checks relevant to the files changed:

- Dart formatting: `dart format .`
- Static analysis: `flutter analyze`
- Flutter tests: `flutter test`
- Rust tests: `cd rust && cargo test`
- Extension validation: use the Rust CLI commands described in [the CLI reference](rust/docs/cli.md).

For changes that cross the Dart/Rust boundary, test both sides when possible and verify the app-level behavior on a supported target. Do not claim a command or device test passed unless it was actually run.

## Documentation expectations

- Keep the root README concise; put detailed instructions in `docs/` or `rust/docs/`.
- Update architecture and API documentation when contracts, ownership, lifecycle, or runtime behavior changes.
- Clearly label incomplete, experimental, or unverified behavior. Do not document planned features as implemented.
- Prefer documenting the actual code over documenting an intended future architecture.

## Working with uncertainty

Inspect the relevant implementation and tests before changing behavior. If code, tests, and documentation disagree, report the discrepancy and use the current implementation as the source of truth until the owner confirms a design change. Avoid speculative abstractions and broad rewrites.

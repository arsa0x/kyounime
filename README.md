# KyouNime

KyouNime is a Flutter application for discovering and consuming anime and manga through installable JavaScript extensions. A Rust core hosts extensions in isolated QuickJS runtimes and exposes validated content data to the Flutter application through Flutter Rust Bridge (FRB).

> **Project status:** Active development. Features and internal APIs may change.

## Project structure

- `lib/` — Flutter application, feature controllers, shared UI, and the extension service boundary.
- `rust/` — extension engine, JavaScript runtime, HTTP/HTML APIs, and extension development CLI.
- `rust_builder/` — Rust build integration for Flutter.
- `integration_test/`, `test/` — integration and unit/widget tests.

## Getting started

See the [development setup guide](docs/development/setup.md) for prerequisites and commands to run, analyze, and test the project.

## Documentation

Start at the [documentation index](docs/README.md).

- [Architecture overview](docs/architecture/overview.md)
- [Development workflow](docs/development/workflow.md)
- [Testing guide](docs/development/testing.md)
- [Extension development](docs/extensions/development.md)
- [Rust core documentation](rust/README.md)

## Contributing

Read [AGENTS.md](AGENTS.md) and the [development workflow](docs/development/workflow.md) before making changes. Keep changes focused, add or update tests, and update documentation when behavior or architecture changes.

## License

See [LICENSE](LICENSE).

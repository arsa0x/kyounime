# KyouNime documentation

This documentation describes the current repository and the expected development workflow. Some parts of the application are still under active development, so treat implementation and tests as the source of truth when a page is marked incomplete or becomes outdated.

## Start here

| I want to… | Read |
| --- | --- |
| Understand the project and its main components | [Architecture overview](architecture/overview.md) |
| Set up the development environment | [Development setup](development/setup.md) |
| Know how to make and integrate changes | [Development workflow](development/workflow.md) |
| Run the available checks and tests | [Testing guide](development/testing.md) |
| Create or debug an extension | [Extension development](extensions/development.md) |
| Understand the Rust extension engine | [Rust core architecture](../rust/docs/core.md) |

## Documentation map

### Architecture

- [Application and extension architecture](architecture/overview.md)

### Development

- [Environment setup and common commands](development/setup.md)
- [Branching, implementation, and review workflow](development/workflow.md)
- [Testing strategy and verification checklist](development/testing.md)

### Extensions

- [Extension development workflow](extensions/development.md)
- [Extension manifest reference](../rust/docs/extensions/manifest.md)
- [Extension API reference](../rust/docs/extensions/api-reference.md)
- [Sandbox and resource limits](../rust/docs/extensions/sandbox-and-limits.md)
- [CLI reference](../rust/docs/cli.md)

## Repository-level instructions

[AGENTS.md](../AGENTS.md) contains the development rules and architectural constraints for contributors and AI coding agents.

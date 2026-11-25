# Development workflow

This page describes the expected way to make changes to KyouNime.

## Choose the right branch

`main` is the integration branch.

- Small, isolated bug fixes, typo fixes, and documentation corrections can be made directly on `main` when they do not create meaningful integration risk.
- New features, refactors that affect multiple layers, API/contract changes, and architectural work should use a dedicated branch.
- Start a feature branch from an up-to-date `main`.

Suggested branch prefixes:

| Prefix | Use |
| --- | --- |
| `feat/` | New feature or user-facing capability |
| `fix/` | Bug fix |
| `refactor/` | Internal restructuring without intended behavior change |
| `docs/` | Documentation-only work |
| `test/` | Test-only changes |

Examples: `feat/content-details`, `fix/extension-install`, `docs/development-guide`.

## Before implementation

1. Read [AGENTS.md](../../AGENTS.md).
2. Read the architecture page relevant to the area being changed.
3. Inspect the current implementation and its tests; do not rely only on an old plan or issue description.
4. Identify which layer owns the behavior.
5. Define the expected behavior and the tests that will prove it.
6. Check whether the change crosses the Dart/Rust or generated FRB boundary.

For a feature that changes multiple layers, write down the intended data flow and contracts before coding.

## During implementation

- Keep the change focused on one concern.
- Prefer extending an existing service, gateway, or controller over introducing duplicate abstractions.
- Keep generated FRB function calls behind `ExtensionService` or an appropriate gateway.
- Keep UI state in Signals-based feature controllers.
- Keep routing in go_router.
- Use dependency injection at service/gateway boundaries so controllers can be tested without a live Rust runtime.
- Do not add extension-specific special cases to generic content pages.
- Avoid large widget files; extract distinct subcomponents when a page grows beyond three distinct widgets.
- Add tests with the behavior rather than postponing all testing until the end.

## Before integration

Review the diff and check for:

- Unrelated files or generated output changed accidentally.
- Direct FRB calls from widgets or feature controllers.
- New dependencies that are not necessary.
- Missing error, loading, empty, and unsupported-capability states.
- Tests that only assert implementation details instead of behavior.
- Documentation that no longer matches the implementation.

Run the relevant commands from the [Testing guide](testing.md). For cross-layer changes, test both the Dart and Rust sides when applicable.

## Commit and merge

Use a concise commit message that describes the change, for example:

- `feat: add content detail loading`
- `fix: handle extension rescan failure`
- `docs: explain extension development workflow`

When the branch is ready:

1. Summarize the behavior and files changed.
2. Report the checks actually run and their results.
3. Call out any unverified platform behavior or known limitation.
4. Open or prepare the integration into `main`.
5. Merge only when the repository owner considers the work ready.

Do not force-push or rewrite shared history unless explicitly requested.

## Keep documentation current

Update the relevant documentation whenever a change modifies:

- Public extension or Dart/Rust contracts.
- Runtime lifecycle, storage, security policy, or resource limits.
- Developer setup/build commands.
- Branch workflow or architectural ownership.
- User-visible feature behavior in a way that affects contributor understanding.

# ADR 0001: Local persistence architecture

- **Status:** Accepted (provisional implementation choice)
- **Date:** 2026-12-15
- **Scope:** Local application data for KyouNime v0.6 and later

## Context

KyouNime needs durable local storage for application preferences, per-section source
selection, bookmarks, watch/read progress, and related structured metadata. The
Flutter application owns presentation and feature workflows, while the Rust core
already owns the extension runtime and is exposed to Flutter through
flutter_rust_bridge (FRB).

The persistence layer should avoid a second database owner in Dart, keep the
dependency footprint small, support structured queries as the application grows,
and remain straightforward to test with temporary database files.

## Options considered

### SQLite

- Mature, widely deployed, and well understood.
- SQL and relational constraints fit the expected relationships and queries.
- The usual Rust integrations rely on SQLite's native C library or a bundled
  SQLite build. That adds a C build/dependency path that this project wants to
  avoid where practical.

### redb

- Embedded and implemented in Rust, without a native SQLite dependency.
- Its key-value and table model is attractive for simple local storage.
- The application would need to own more of the indexing and query patterns as
  bookmarks, progress, and content metadata become related. That is possible,
  but less direct than SQL for the expected data model.

### Stoolap

- Embedded SQL database implemented in Rust.
- Provides SQL tables, constraints, and queries while avoiding SQLite's C
  dependency chain.
- Its maturity and ecosystem are smaller than SQLite's, so the choice carries
  more compatibility and operational risk and must be validated on target
  Android devices.

## Decision

Use **Stoolap 0.5.2** as the initial embedded database implementation.

The choice prioritizes a pure-Rust dependency path while retaining SQL for
structured application data. This is a pragmatic implementation choice, not a
claim that Stoolap is more mature or universally better than SQLite.

The choice remains subject to validation on supported Android architectures,
real-device lifecycle tests, and observation of database size and query
performance. If those checks expose reliability or performance problems, the
storage implementation can be reconsidered behind the Rust persistence
boundary.

## Ownership and boundaries

- Rust owns the database connection, schema, migrations, and all SQL.
- Flutter must not issue SQL or open a second connection to this database.
- Flutter accesses persistence operations through FRB APIs and the
  application-level `ExtensionService`.
- Feature controllers depend on feature-facing stores/gateways rather than
  importing generated FRB bindings directly.
- The application database lives in the platform application-support directory
  as `kyounime.db`.
- Large media files and disposable caches remain in the filesystem; they are
  not stored as database blobs.

## Lifecycle and migration policy

- Initialize the database during application service startup before features
  access preferences.
- Keep schema migrations in `rust/src/persistence/migrations/`, ordered by
  monotonically increasing integer versions.
- Track applied versions in `schema_migrations`.
- Keep migration SQL idempotent. Stoolap currently does not support DDL inside
  transactions, so schema DDL runs outside the transaction that records the
  migration version. If recording the version fails after DDL succeeds, the
  migration may run again; idempotent DDL makes that retry safe.
- Do not silently ignore database initialization, query, or migration errors.
  Return them through the Rust API boundary so the application can handle them.
- Use isolated temporary database files for persistence tests.

## Source preference recovery

A stored extension ID that is not present in the current compatible source list
falls back to the first available source for the current session. The stored ID
is retained so a temporarily unavailable or disabled extension can be restored
automatically if it becomes available again. The application does not currently
have enough lifecycle information to distinguish a temporary absence from a
permanent uninstall; it therefore does not silently delete the preference.
Explicitly choosing another source replaces the stored value. If no compatible
source exists, the section remains empty until one becomes available.

## Consequences

- Application persistence stays behind a small Rust-owned boundary.
- SQL can support preferences, bookmarks, progress, and related metadata
  without adding a separate database per feature.
- Stoolap-specific behavior, especially DDL migration semantics and Android
  runtime compatibility, must remain covered by tests.
- The database engine is an implementation detail; Flutter feature code should
  not depend on Stoolap types or SQL.

# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | The test launcher owns a postmaster and runs the existing test process. |
| T2 State | No | The launcher owns disposable files only. It adds no persistent state or recovery protocol. |
| T3 Concurrency | Yes | Test files share a running postmaster. The scheduler's receipt writes outlive the response. |
| T4 Boundaries | Yes | A child process gets the embedded path through a Serverpod environment override. |
| T5 Volume | No | The launcher opens one administrative connection at a time and creates one directory per invocation. |
| T6 Risk | Yes | Disabling durability on a real database could cause data loss. |

TIER: FULL

## Context

- `server/kaname_server/config/test.yaml:13-19` identifies the embedded test database. `server/kaname_server/test/integration/support/scratch_database.dart:27-34` creates an isolated database under the `test` run mode.
- `mise.toml:314-317` runs the default server tests. `server/kaname_server/test/browser/sign_in_browser_test.mjs:118-126` starts the browser tests' in-process server. The opt-in live import at `mise.toml:328-331` stays unchanged so its timing is measured with durable settings.
- The character fixture writes receipts through the scheduler callback (`server/kaname_server/test/integration/support/character_fixture.dart:281-288`). The test reads the database right after the HTTP response (`server/kaname_server/test/integration/esi/character_receipts_test.dart:41-54`). `packages/kaname_esi_scheduler/lib/src/scheduler.dart:135-145` provides a drain for admitted writes.

## Decisions

### D1: Own the disposable cluster for the life of the command

- **Choice:** Require the effective `test` database config to match fixed values before starting Postgres: `PostgresDatabaseConfig`, path `.serverpod/test/pgdata`, host `localhost`, port `0`, database `kaname_test`, and user `postgres`. Allocate an exclusive invocation directory in the system temporary directory. Put PGDATA under `<invocation>/pgdata` so its sibling `<invocation>/run` socket directory is also private. Deep checkout paths do not leave enough room for absolute Unix socket paths (`server/kaname_server/lib/src/static_data/postgres_settings_resolver.dart:62-78` and `server/kaname_server/test/integration/affiliation/affiliation_refresh_test.dart:364-366`).
- Start through the public embedded Postgres API on a Unix socket. Check the postmaster's `data_directory` against the fresh directory before executing `ALTER SYSTEM` for the two settings. Stop and restart that cluster before publishing its path. This avoids waiting on the asynchronous `pg_reload_conf()` signal. Verify both active settings with `SHOW`.
- Pass absolute `<invocation>/pgdata` only to the Dart test or Node browser-check subprocess through `SERVERPOD_DATABASE_DATA_PATH`. Direct IDE runs and the opt-in live import keep durable defaults. Inherit child stdout and stderr. On SIGTERM, forward the signal and wait for the child to exit. Do the same for SIGINT outside a terminal. On terminal Ctrl+C, the foreground process group already gets SIGINT, so do not send a second one. Stop Postgres, confirm it exited, and remove the invocation directory. Return a failure status on interruption. The launcher owns signal handling instead of installing the dependency's automatic exit hooks.
- `_RouteRig.start` reads `postmaster.pid` at the hardcoded durable test path (`server/kaname_server/test/integration/static_data/bundle_route_test.dart:871-888`). Make that test use `SERVERPOD_DATABASE_DATA_PATH` when set and `.serverpod/test/pgdata` otherwise.
- **Rejected:** Tune the existing shared cluster after tests attach. That would need coordination between concurrent files and could reopen damaged data after a hard stop. Do not patch the package.
- **Reversal cost:** Low. The API and database settings changes are confined to test tooling.
- **Important:** Yes. The design determines which postmaster can lose durability.
- **Chosen by:** agent

### D2: Wait before inspecting receipts

- **Choice:** Keep the fixture's scheduler and expose its drain to tests. Await it before reading stored receipts or the fixture's in-memory receipt list, and before later work that depends on a previous receipt's append or `beforeAppend` hook. In particular, drain between the two Skills calls in `A delayed receipt keeps its admission snapshot`. Leave HTTP behavior and scheduler writes unchanged.
- **Rejected:** Sleep, retry the assertion or wait for the detached write in the production response path.
- **Reversal cost:** Low. This only changes test assertions and fixture lifetime.
- **Important:** No.
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | Throwaway server tests and receipt assertions only | Real database, dependency or product changes | Low | Yes | User |
| D1 | Cluster ownership | Fresh cluster per test command | Change a cluster that tests already share | Low | Yes | Agent |
| D2 | Receipt ordering | Drain before reading | Sleep, retry or change the HTTP contract | Low | No | Agent |

## Assumptions

- **A1:** The supported Serverpod APIs start a fresh embedded cluster and attach from children that receive an absolute `SERVERPOD_DATABASE_DATA_PATH`. The pinned API is documented in [Serverpod 4.1.2's embedded Postgres design](https://github.com/serverpod/serverpod/blob/4.1.2/docs/design/serverpod_embedded_postgres_spec.md). Confirm shared attachment from two test files and verify that a child exiting cannot stop the launcher's postmaster. Confirm `bundle_route_test.dart` passes under the launcher without a `.serverpod/test/pgdata` directory. Depends on D1.
- **A2:** The embedded socket is in `../run` relative to PGDATA. Confirm that invocations use different sockets and that the actual absolute socket paths fit within the Linux 107-byte limit. Depends on D1.

## Carried constraints

- **C1:** The test command never weakens durability on an existing, development or external cluster. Kind: invariant. Destination: spec: specs/server-runtime/spec.md → Requirement: The test command uses a disposable Postgres cluster
- **C2:** Receipt assertions and later actions that depend on the receipt append or its hook wait for the scheduler, not the HTTP response alone. Kind: invariant. Destination: doc comment: `server/kaname_server/test/integration/support/character_fixture.dart` `CharacterFixture.drainReceipts`

## Diagrams

T1, process ownership:

```mermaid
flowchart LR
    Command[Test launcher] -->|owns| PG[Disposable postmaster]
    Command -->|starts| Tests[Dart test process]
    Tests -->|connects| PG
```

T3, receipt order:

```mermaid
sequenceDiagram
    participant Test
    participant Scheduler
    participant Log as Receipt store
    Scheduler-->>Test: HTTP response
    Test->>Scheduler: Drain writes
    Scheduler->>Log: Complete admitted append
    Scheduler-->>Test: Drain complete
    Test->>Log: Read receipts
```

T4, settings handoff:

```mermaid
flowchart LR
    Config[Test config] --> Gate[Validate config and ownership]
    Gate --> Verify[Restart Postgres and verify settings]
    Verify -->|private data path| Child[Test subprocess]
```

## State & ownership

| State | Owner | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| `<invocation>/pgdata`, `<invocation>/run` and durability settings | Test launcher | One invocation | New directory each invocation; remove only after Postgres exits | The postmaster at the verified path |
| Database for each test group | Existing fixture or `withServerpod` | One group | Existing teardown | Test postmaster |
| Detached receipt writes | Existing scheduler | Until append completes | Existing drain waits for admitted writes | Receipt store |

## Failure & visibility

| Failure | Recovery | Retry safe? | Visibility |
|---|---|---|---|
| Config points elsewhere or `SHOW` disagrees | Start no tests. If the launcher started Postgres, stop it and confirm exit before removing its directory. | Fix the config or inspect the startup error | Command exits with an error |
| Test process exits, fails or receives a termination signal | Wait for the child to exit, stop Postgres, confirm exit and remove its directory | Yes, each invocation starts fresh | Test exit status or signal status |
| Postgres does not stop | Keep the directory | A new invocation does not reuse it | Print the path and exit nonzero |
| Launcher or cluster is killed | The next invocation creates a new directory and ignores the old one | Yes, no data is reused | SIGKILL can leave a postmaster running. Check the identity in `postgres.pid` in the old invocation directory and use the matching bundle's `pg_ctl stop -D <invocation>/pgdata` before removing it. |

## Resource bounds

| Resource | Bound | At the bound | Timeout |
|---|---|---|---|
| Postmaster | One for each running command | Concurrent test files share it | Embedded launcher limits startup and shutdown |
| Admin connections | One open at a time | Close before restarting or starting tests | Existing Postgres client limits |
| Files and postmasters from hard stops | At most one directory and one postmaster per interrupted invocation | Never reused or removed by another run | A developer can stop the orphan and remove its directory by the procedure above. |

## Flow & state gaps

The child gets no path until both settings are active. A failed initialization, configuration change or restart starts no tests. Parallel files do not change cluster settings. A later invocation cannot attach to a prior invocation's directory because the launcher allocates the path itself. The test command forwards its child exit code after cleanup.

## Mechanism ledger

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Fresh path per invocation | Yes | A hard stop can damage the entire cluster when `fsync` is off. | A supported test-only cluster mechanism that discards data at exit. |
| Reload polling or locking across test files | No | The launcher verifies startup before test files can attach. | A supported synchronous configuration change would remove the second start. |
| Receipt drain | Yes | HTTP completion does not prove receipt completion. | None while the log write remains detached. |

## Risks / trade-offs

The first run initializes a clean cluster and startup restarts it once. Compare the same focused file before and after to separate the reduction in writes from any change in wall time. CI runner timings are an indication, not a performance assertion.

## ADRs

- **In force:** ADR 0012. Test Postgres still uses a Unix socket and workers still receive resolved connection settings. The live import keeps durable settings so its duration and WAL measurements remain valid.
- **To record:** None. No production architecture changes.

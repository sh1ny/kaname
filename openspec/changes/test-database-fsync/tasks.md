# Tasks

## Test map

| Requirement | Scenario | Check | Test name | State |
|---|---|---|---|---|
| `server-runtime` → Each run mode uses its defined Postgres | Test run needs no external database | `mise run test:server:server -- test/integration/test_database_durability_test.dart` | Uses Postgres with the expected durability | green (existing embedded startup confirmed by the baseline receipt run) |
| `server-runtime` → Each run mode uses its defined Postgres | Embedded data is not tracked | Inspect the live child path and `git check-ignore` for the durable default | Data stays outside tracked paths | green (durable default ignored) |
| `server-runtime` → The test command uses a disposable Postgres cluster | Tests in one invocation share a disposable cluster | `test/integration/test_database_durability_test.dart` and parallel child probe | Uses Postgres with the expected durability; concurrent children share a postmaster | green |
| `server-runtime` → The test command uses a disposable Postgres cluster | The next invocation ignores an interrupted run's data | Launcher process check with an interrupted cluster | A new invocation does not open damaged PGDATA | green |
| `server-runtime` → The test command uses a disposable Postgres cluster | A different database is configured | `test/integration/test_database_durability_test.dart` | Rejects an overridden database before starting tests | green |

## 1. Isolate Postgres and drain receipts

- [x] 1.1 Verify A1 and A2 with concurrent child connections, socket paths, child exit, and the bundle route suite on the launched database. Record the baseline durability settings and flush counts.
- [x] 1.2 Implement C1 and verify the config guard, live settings, and restart after interruption. Run the same focused receipt file to measure the flush and wall-time difference.
- [x] 1.3 Implement C2 and verify `character_receipts_test.dart` and `scoped_skills_test.dart`.

The durability test first failed with `fsync=on`. With the launcher, both settings read `off` from the live database. Two test files shared one postmaster but used different databases. A new invocation ignored damaged data left by a killed run. The same receipt command recorded 56 versus 4 WAL syncs and took 15.50 s versus 15.47 s. These measurements are not test thresholds.

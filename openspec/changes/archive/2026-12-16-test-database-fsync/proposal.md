# Proposal

## Why

The embedded Postgres used by server tests forces writes to disk even though the tests discard their data. Receipt assertions also sometimes read history before the detached write completes, as in [CI run 49650651849](https://github.com/sh1ny/kaname/actions/runs/49650651849).

## What Changes

- Run the default server tests and browser check on an embedded Postgres that the test command creates for that invocation. Disable `fsync` and `full_page_writes` on that cluster only. Keep the opt-in live import benchmark durable.
- Wait for the scheduler's receipt writes before fixture assertions read them.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `server-runtime`: The default server test command and browser check use a new disposable embedded cluster per invocation. Development and real installations retain their existing durability settings.

## Impact

Test startup and fixtures only. Declare the existing lockfile entry for `serverpod_embedded_postgres` 4.1.2 as a direct dev dependency. No database migration or product behavior change. This is maintenance alongside M4, not a milestone deliverable.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** User: “Take ordinary technical choices yourself and record them; ask me only if the scope has to change.”

### S1: Limit reduced durability to throwaway tests

- **Choice:** Turn both settings off for throwaway test clusters and fix the receipt race in the tests that share the fixture.
- **Rejected:** Change development or self-host durability, modify Serverpod packages, or change the scheduler's production behavior.
- **Reversal cost:** Low. No real data or schema changes.
- **Important:** Yes. A change to durability outside tests risks data loss.
- **Chosen by:** user

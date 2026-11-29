# Proposal

## Why

Kaname pins `postgres` at 3.6.0 because the static-data settings design expects Serverpod's pool to replace a connection after a cancelled query. Version 3.7.0 can reuse an idle connection after a callback throws a non-driver exception. Verify that reuse cannot leak the previous borrower's state before accepting the upgrade.

This is off-milestone maintenance for owner item 136. It preserves the M1 static-data safeguards and claims no milestone exit criterion.

## What Changes

- Run the real Serverpod pool probe against `postgres` 3.7.0 before changing the dependency pin. Record backend identity, reset behavior and timings for a clean cancellation and for a withheld reply. Rerun the named status and report bounds scenarios.
- If both borrowers see clean state and the existing design still holds, supersede the archived A13 assumption in this change's design, update its regression test and pin 3.7.0. Stop for an owner decision if either condition fails.
- Make the existing report connection-loss test deterministic. Keep its real sockets, assertions and production behavior.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. The existing public deadline, admission and isolation guarantees stay in force.

## Impact

Server dependency, workspace lockfile, third-party notices, the static-data connection probe and the report connection-loss test. No production code, schema, public API or read budgets change.

Specwright's branch gate found a clean Orca-created branch instead of a checked-out `main`. Under the approved workaround, the pinned `sw` 0.39.1 was installed only in this worktree, `main` and `origin/main` had no archive with this name, and the existing branch, local `main` and refreshed `origin/main` all pointed to `de895771acdadd073fff5a4e23f25f34be16094b` before scaffolding.

After #58 merged, the branch had no commits to replay and fast-forwarded to `b173ab5d95f9870ae70ed955509a12c3f009b049`. Resolve the final pin on top of that commit to preserve #58's dependency updates.

## Decision Making

DECISION_MAKING: all
- **Source:** setting

### S1: Conditional dependency upgrade

- **Choice:** Verify 3.7.0 against the real pool. Upgrade it only if the next borrower sees clean state and the existing static-data design still holds.
- **Rejected:** Bump the dependency on changelog evidence alone. The changelog does not establish what happens after Serverpod wraps an error.
- **Reversal cost:** low
- **Important:** yes (the upgrade depends on evidence about session isolation)
- **Chosen by:** user

### S2: Roadmap placement

- **Choice:** Off-milestone maintenance without an exit criterion.
- **Rejected:** Count the dependency upgrade towards M3. It advances no M3 exit criterion.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user

### S3: Fix the report fault timing in this change

- **Choice:** Replace the real statement-timeout race and the reconnect retry with test-only fault barriers. Keep the report test's existing assertions. The owner approved this scope on item 136, decision `e4239`.
- **Rejected:** Keep the old report case as baseline evidence and defer its timing race. CI still runs that case on this branch.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user

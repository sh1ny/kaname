# Review

## Metadata

- **Round:** 2
- **Prior round:** REVISE. The draft needed an independent lock-release check, stronger cancellation evidence, deterministic report fault timing, and corrected work bounds.
- **Reviewer:** cross-model CLI (Codex)
- **Reviewed:** Rechecked only the two Required Changes in round 2 against the amended `design.md`. Used tracked sources to verify the report assertions and the existing waiter filter. The worktree code is the original discovery trial. No files were edited and no tests ran.

## Findings

### Critical (blocking)

None.

### Moderate

1. **The held-reply probe could pass when PostgreSQL never received the cancellation.** The previous design checked only the opening CancelRequest bytes. If forwarding failed, the driver timeout could close the original socket and release the lock without PostgreSQL producing a cancellation reply. The test needed to correlate the blocked statement and the server's cancellation response with the same backend. **Addressed.**
2. **The report barrier could reject a valid waiter on a reused backend.** The existing observer permanently excluded previously seen PIDs. The missing-reply read could reuse the backend from the second cut and wait on the correct table-lock holder, yet the observer would reject it. The barrier needed to identify the current read on each attempt. **Addressed.** (`server/kaname_server/test/integration/static_data/report_route_test.dart:931` in the reviewed baseline.)

### Suggestions

None.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. **Addressed in Risks / trade-offs.** The proxy must observe and forward the complete CancelRequest for the backend executing the blocked probe statement. The flowing branch still requires SQLSTATE `57014`. In the held branch, the direct observer must see the same PID, backend start time, and SQL transition from waiting on the independent holder to `idle in transaction (aborted)` while the holder still holds the lock and the reply remains gated. With the blocker still held and no server statement timer, this supplies server-side evidence of cancellation before the driver reports its 75-second timeout. The gate stays closed through that timeout. The design retains the fresh borrower snapshot, the independent acquisition of the exact advisory lock, and one generous outer hang guard. Elapsed time, backend reuse across checkouts, and reset commands remain observations. [Amended design](design.md#risks--trade-offs).
2. **Addressed in Flow & state gaps.** Each socket cut and the missing-reply read requires a fresh observation of the current report statement waiting on the test's table-lock holder. The observer accepts reused PIDs. The test-only timeout override applies to all three blocked reads, with a whole-test hang guard for the observer. The fixture keeps one pooled connection and runs one recovery query after each cut session future settles. It preserves the real socket cuts, fake-clock deadline and token-grace assertions, work counts, the oversized-payload transfer bound of less than 128 KiB, and the missing-reply assertions: pending at 11 seconds, `reportBusy` at 12 seconds, and `reportTooLarge` for the following read after replies resume. [Amended design](design.md#flow--state-gaps); `server/kaname_server/test/integration/static_data/report_route_test.dart:947` in the reviewed baseline.

CHANGES_APPLIED: yes

## Rebuttals

None.
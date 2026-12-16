# Review

## Metadata

- **Round:** 3
- **Prior round:** Round 2, APPROVE_WITH_CHANGES: M1–M4 resolved, one new Moderate finding (M5) open, S-1–S-3 adopted, S-4 new, no Critical findings.
- **Reviewer:** cross-model CLI (Claude CLI)
- **Reviewed:**
  - Change artifacts: `proposal.md`, `design.md`, `specs/server-runtime/spec.md`, round 2 `review.md`
  - Rules: `AGENTS.md` and the ten named project skills (`SKILL.md` files only)
  - M5 sources: `bundle_route_test.dart` (`_RouteRig`), `server/kaname_server/config/test.yaml`, and a search of `server/` for hardcoded cluster paths
  - S-4 sources: `sign_in_browser_test.mjs` (harness ownership, cleanup and signal handlers), `mise.toml` (test tasks)

This was a read-only recheck of M5, and nothing was executed. M1–M4 keep their round 2 dispositions: the current artifacts still contain the text that resolved them, but their other cited sources were not reopened. A1 and A2 remain assumptions to confirm during implementation.

## Findings

### Critical (blocking)

None.

### Moderate

**M1. Private sockets and path length: resolved in round 2 by an accepted alternative.** D1 still puts `<invocation>/pgdata` and `<invocation>/run` in an exclusive system-temp directory. A2 still covers distinct sockets and the 107-byte limit.

**M2. Interruption and partial startup: resolved in round 2.** D1 and the failure table still cover waiting for the child, confirming that Postgres exits, cleanup, failure status and SIGKILL recovery. The S-4 edit changes only who delivers a terminal SIGINT.

**M3. Receipt race between the two reads: resolved in round 2.** D2 and C2 still require the drain before reads and before later dependent work, including between the two Skills calls.

**M4. Live import measurements: resolved in round 2.** The proposal, design and spec still keep `test:sde-live` on durable defaults.

**M5. The route test hardcodes the old cluster path: resolved.**
- D1 now names `_RouteRig.start` and requires `SERVERPOD_DATABASE_DATA_PATH` when set, with `.serverpod/test/pgdata` otherwise. This covers both launcher and direct IDE runs.
- The launcher passes an absolute path to the Dart test subprocess, so the test can read that variable. The rest of the lookup takes the data and socket directories from `postmaster.pid` itself (`bundle_route_test.dart:884-888`), so it needs no other change.
- A1 now requires `bundle_route_test.dart` to pass under the launcher without a `.serverpod/test/pgdata` directory. That check would expose any remaining use of the old path.
- A fresh search of `server/` found no other test that connects through the hardcoded path.

### Suggestions

- **S-1. Fixed values in the configuration gate:** adopted in D1.
- **S-2. Direct dev dependency:** adopted in the proposal's Impact.
- **S-3. Child exit must not stop the postmaster:** adopted in A1.
- **S-4. Avoid delivering Ctrl+C twice:** adopted in D1.
  - The launcher forwards SIGTERM, and forwards SIGINT only outside a terminal. On a terminal Ctrl+C it relies on the process group's delivery and waits for the child. This protects the browser driver's `process.once` cleanup (`sign_in_browser_test.mjs:1012-1019`).
  - Not required: during implementation, check both a real terminal Ctrl+C and a SIGTERM sent only to the launcher. A SIGINT sent only to the launcher's PID while it is attached to a terminal will not reach the child. The launcher then waits for the child to finish, so use SIGTERM for a targeted stop.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

All required changes are satisfied, and none remain:

1. Round 1 changes 1–4 (M1–M4): satisfied, as recorded in round 2.
2. Round 2 change 1 (M5): satisfied in `design.md` D1 and A1. The wording differs from the requested text, but the requirements are the same.

CHANGES_APPLIED: yes

## Rebuttals

- **M1:** fixed with a different layout (`design.md` D1 and A2; delta spec's modified requirement). The departure from round 1's exact edit is **accepted by reviewer**.
- **M2:** fixed (`design.md` D1, Failure & visibility, Resource bounds). Wrapping Node instead of the harness is **accepted by reviewer**.
- **M3:** fixed (`design.md` D2 and C2).
- **M4:** fixed (`proposal.md`, `design.md` and the delta spec).
- **M5:** fixed (`design.md` D1, `_RouteRig.start` bullet, and A1).
- **S-4:** adopted (`design.md` D1, signal handling).
# Review

## Metadata

- **Round:** 1
- **Prior round:** none
- **Reviewer:** Fresh-context OMP reviewer
- **Reviewed:** `proposal.md`, `design.md`, roadmap M4 and M4b, strategy R17/R32/R51/R57/R75, architecture, ADRs 0001–0006, 0008–0010, 0012 and 0013, the cited workspace and deployment sources, CI workflow, workspace tests, Dockerfile tests, dependency manifests, licence policy, notices and both requested skills. Static review only. External release metadata, advisory searches, runner availability and download checksums were not independently verified.

## Findings

### Critical (blocking)

**C1. Adding the workspace members breaks existing CI and the server image build.**

Breaks behaviour on main. `proposal.md:33–38` adds two workspace members but explicitly excludes deployment changes.

1. `tools/kaname_tools/test/workspace_test.dart:69–99` compares the actual workspace against an exact list. Both additions fail that assertion.
2. `tools/kaname_tools/test/dockerfile_test.dart:186–200` requires every workspace member's pubspec in both the Dockerfile and its build-context allowlist.
3. `deploy/server.Dockerfile:43–59` resolves the entire workspace with the lockfile enforced. Neither new pubspec reaches that build context. The existing CI `stack` job builds this image.

Include the two pubspec entries in `deploy/server.Dockerfile` and `deploy/server.Dockerfile.dockerignore`, and update the workspace assertion. Amend the proposal's impact and C1 cleanup instructions accordingly. No spike source needs to enter the server image.

**C2. W7 and W8 can pass after losing previously saved data.**

Breaks H5 and the owner's S4. `design.md:103–104, 135` and the sequence diagram check the 200 new entries, then compare the database against its own post-write state.

Suppose the second writer loses an existing outbox entry or damages a record from W1, but all 200 new entries survive. W7 passes. W8 computes its reference digest after the damage, so it passes too.

Use the deterministic workload to establish the expected pre-W7 contents plus both writers' distinct additions. Check that expectation after W7 and again after reopening, from both tabs on web. Specify that both writers have started before either finishes. Otherwise sequential browser commands can produce the same passing result.

Report the concurrent-write scenario actually exercised, not a universal guarantee against every possible interleaving.

**C3. W9 does not establish H7 across the browsers covered by S4.**

Breaks the owner's web requirement. `design.md:64, 106, 119` permits H7 to pass from a browser check that agrees with one blocked Chrome profile.

A check can correctly report that Chrome blocks storage while missing a silent fallback in Firefox or Safari. The proposed evidence would still award H7 a pass. A4 also leaves open whether the Chrome profile actually prevents persistence.

Require evidence that saving was unavailable and that the app could detect it before relying on the write. Distinguish the blocked case from normal persistent operation. Assess detection separately for each browser, using documented behaviour where a run is unavailable. An unexercised failure mode is unproven, not a pass.

**C4. W5 checks the final result, not an atomic switch, and applies the wrong deletion rule.**

Breaks H10 and risks rejecting a suitable store. `design.md:67, 101` requires no build 1 rows to remain.

An implementation can commit the removal of build 1, expose a partially populated build 2, finish it, and roll back build 3 correctly. W5 passes despite a non-atomic successful replacement.

Conversely, the existing static-data contract retains a previous build for rollback. See ADR 0004 and `packages/kaname_static_data/lib/src/static_data_store.dart:305–317, 489–508`. Retaining build 1 is not evidence of failure.

Check the **active** build before, during and after replacement, including the failed import. Establish that readers never see a partially switched build. Do not prescribe deletion of inactive rows. Apply this hard requirement to desktop solo. Web has no solo importer, and mobile's static-data source remains open under R57 and ADR 0013.

**C5. The recommendation rule allows unproven hard requirements to disappear.**

Breaks the requested evidence-based comparison. `design.md:54, 66, 126, 141–148, 190–192` disqualifies a known failure but does not state what happens when a hard requirement has no supporting evidence.

For example, Safari automation may fail under A3. The web build succeeds, Safari is marked built only, and the candidate has no recorded H6 failure. D9 can still send a recommendation as though all hard requirements were established. A web build is not even a Safari-specific execution.

H9 has a similar gap. Every proposed native run uses Flutter. None establishes that the adapter works without importing Flutter.

Distinguish a demonstrated pass, demonstrated failure and an unproven requirement in the comparison. Keep the existing three evidence labels. For H9, inspect the adapter and its dependencies and label that evidence accurately. Do not present an unresolved hard requirement as satisfied. Bring unresolved requirements to the owner before recommending a store as meeting them.

### Moderate

**M1. Distinguish a wasm release build from the code that actually ran.** `design.md:65, 119, 126` conflates the two and then calls release builds built only. `app/web/flutter_bootstrap.js:16–18` documents the product's Chromium wasm path and Firefox/Safari CanvasKit fallback. `tools/kaname_tools/lib/src/webbuild.dart:113–141` checks both compiled targets. Record the actual runtime for each browser. A successful fallback run supports product compatibility, not a claim that the Dart wasm executable ran there.

**M2. H5's origin is stronger than its citations.** ADR 0009 requires reusable jobs and an in-process solo adapter. ADR 0012 describes worker-owned Postgres connections on the server. Neither requires two independent native database writers. Keep the experiment, but identify direct concurrent access as a proposed selection constraint rather than an existing architectural obligation. Otherwise a candidate that safely serializes access could be excluded for a requirement the owner did not set.

**M3. P1 can turn into an accidental hard requirement.** W3 expects a watch notification, while the failure table makes any failed step turn the job red. A candidate without query watches should receive a negative P1 result, not hang until the job deadline or prevent H5–H10 from being assessed. Likewise, a failed migration should leave dependent steps unproven rather than generate a series of apparent independent failures.

**M4. The dependency and size comparisons use different baselines.** `design.md:38, 158` compares lockfile additions with application dependencies and describes empty-app builds as application-size evidence. The product already declares `sqlite3` in `app/pubspec.yaml:37` and uses it in `app/lib/esi_sso/data/native_session_store.dart:47`. A package already present for the server can still be new to the client. Separate workspace additions, client dependencies and measured spike binaries. Do not report the latter as incremental product size.

**M5. Tighten the candidate facts and licence claims.** `design.md:32–43` establishes a conflict involving `drift_dev` 2.36.0, not necessarily the drift runtime alone. State which generator/runtime combination was ruled out. Link the exact source for the claimed silent memory fallback and date the advisory searches with their package/version scope. `licence-policy.yaml:10–19` explicitly excludes native platform dependencies from automated checking. Its allowlist alone cannot establish the licence of every bundled native component. These are evidence limitations, not findings that the external claims are false.

**M6. The evidence layout and CI estimates disagree with the target matrix.** D3 says one job per target but web requires two machines. Its estimates total 115 runner-minutes across seven jobs, consistent with roughly two hours, but the stated 15-minute lower bound for completion is shorter than either estimated 25-minute mobile job. D5 and the resource table should distinguish each browser's results so one web result cannot replace another. Keep the wall-clock figure explicitly provisional.

**M7. Clarify the relationship to existing ADRs.** ADR 0010 rejects `build_runner` for presentation-state generation. If drift wins, ADR 0028 should explain the storage-only scope of S3 without changing that presentation rule. ADR 0006 limits what may enter the offline cache, and ADR 0013 explicitly separates the existing bundle cache from this store. Neither requires additional product behaviour in the spike.

### Suggestions

**S1. Correct the source citations.** The CI trigger and build ranges, serving flag and licence allowlist support their narrow claims. Expand `workspace.dart:129–130` to include `:78–85, 126–130` for package discovery and membership. Expand `purity.dart:16–17` to `:12–17, 48` for the dependency restriction. Cite ADR 0004 for atomic static-data replacement.

**S2. Keep the workload claims narrow.** W1 is a useful additive migration check, subject to A1. W2 establishes rollback on a deliberate exception, not crash recovery. W4 checks value round-tripping after migration, not H3 itself or remediation of the historical advisory. W6 should use deterministic UUIDv7-shaped IDs if the comparison claims to exercise ADR 0008's column convention. R51 remains correctly outside this spike.

**S3. What can we delete?**

- Delete the three-way application-size builds on Linux and web. P4 is optional, and the existing shared dependency setup makes the result difficult to interpret. Keep the required release builds and inventory of native and web files.
- Delete the advisory-shaped literal from W4. Ordinary text round-tripping is enough. Advisory status belongs in the dated source review.
- Delete the scratch binary-size figures from the design. They cannot serve as committed run evidence.
- Delete the requirement to reproduce every candidate failure using its own documented example. Some failures concern combinations the examples do not cover. Keep the requirement to distinguish adapter mistakes from candidate failures.

Keep the shared workload, separate workflow, committed evidence, non-gating timings and owner-first ADR sequence. Those directly serve the request.

## Verdict

VERDICT: REVISE

## Required Changes

Resolve C1–C5 before task planning. None requires another candidate, a product storage interface, a new testing framework or a change to the owner's S1–S4 decisions.

CHANGES_APPLIED: n/a

## Rebuttals

None. First-round review.
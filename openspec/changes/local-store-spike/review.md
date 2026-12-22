# Review

## Metadata

- **Round:** 2
- **Prior round:** 1 (REVISE, findings C1 to C5)
- **Reviewer:** Fresh-context OMP reviewer
- **Reviewed:** Round 1 review, revised `proposal.md` and `design.md`, workspace membership and purity checks, workspace and Dockerfile tests, server Dockerfile and ignore file, root pubspec, web bootstrap, licence policy, ADRs 0004 and 0013, the static-data store contract, and both requested skills. Static review only. The scratch probes were not independently reproduced.
- **Re-check:** Compared the three Required Changes in the round 2 `review.md` against the revised `design.md`. Also confirmed the two D3 wording corrections. The original findings below are retained for the record.

## Findings

### Critical (blocking)

**C4. Partially closed. W5 still has two contradictory expectations.**

Breaks the proposed workload and risks an unsupported H10 result.

1. W5 starts a read before **each** import and requires every read to return one complete build. Before build 1, the new database has no active build. A correct implementation fails that check.
2. W5 requires build 2 to be active at the end, but does not require it immediately after its successful import. Suppose the switch fails silently, leaving build 1 active. The failed build 3 import then mistakenly activates build 2. Every read can return a complete build and the final check passes, despite both switches behaving incorrectly.

The revised desktop scope and permission to retain previous builds are correct. Both agree with ADR 0004 and `static_data_store.dart:489–508`. The remaining fix is to specify the expected active build at each observation.

**Re-check: Closed.** See Required Change 1.

### Moderate

**W9 needs to distinguish an expected refusal from a workload failure.**

D2 expects a write followed by a reload in the blocked profile. The failure table treats an error during a step as a failed step. A candidate that correctly reports unavailable storage and refuses to open or write could therefore receive a negative result for precisely the behaviour H7 asks for. Count a confirmed storage refusal separately from an unexpected adapter error.

**Re-check: Closed.** See Required Change 2.

### Suggestions

#### Round 1 findings

| Finding | State | Evidence |
|---|---|---|
| C1 | Closed | Proposal Impact, S6 and design Context cover both manifests in both deployment files and the workspace assertion. The existing Dockerfile test requires exactly those entries. |
| C2 | Closed | W6 establishes overlap after each writer's first entry, checks the expected complete contents from both tabs, and W7 checks them again after reopening. The report limits its claim to the exercised overlap. |
| C3 | Closed | W9 distinguishes normal and blocked operation per browser. An ineffective blocked profile or an untested Safari failure mode cannot earn a pass. |
| C4 | Closed on re-check | H10 has the right scope and retention rule. W5 now specifies the expected active build at every observation. |
| C5 | Closed | The three requirement outcomes distinguish missing evidence from failure. Unproven results go to the owner. D3 adds a committed plain Dart run for H9. |
| M1 | Closed | D3 records the actual browser runtime and separates native release builds from execution. |
| M2 | Closed | Owner decision S5 establishes the requirement and permits a single database owner. |
| M3 | Closed | W8 runs last as a preference. W1 failure no longer prevents subsequent checks. |
| M4 | Closed | The candidate table separates lockfile and app dependencies. D6 drops whole-app size claims. |
| M5 | Addressed in design | The incompatible generator pair, fallback source location, advisory date and native licence review are identified. The report must provide the promised evidence. |
| M6 | Closed | D3 accounts for the second web job and revises the estimate. D5 separates browser results. |
| M7 | Closed | Carried constraint C2 preserves ADR 0010's presentation-state rule. The spike adds no product cache behaviour. |
| S1 | Addressed | The workspace, purity and static-data citations were corrected. |
| S2 | Addressed | D2 and Flow & State Gaps narrow the workload claims and specify UUIDv7-shaped IDs. |
| S3 | Addressed | The proposed size builds, advisory-shaped test literal, scratch binary-size comparison and mandatory example reproduction are gone. |

#### What can we delete?

- Delete W5's reads before and halfway through the initial seed. Build 1 establishes the starting state. The two subsequent imports exercise replacement and failure. **Applied.**
- Delete the duplicate decision-summary table if the schema permits it. The individual decisions already contain the information, and the summary's D3 still omits the second web job. **The table remains, but its D3 row now explicitly names the second web job for Safari.**
- Delete “W1 to W9” from the web row in D3. “W1 to W8 in all three browsers; W9 in Chrome and Firefox” states the intended coverage without implying a Safari result. **Applied.** The revised web row specifies that coverage.

Keep the plain Dart run, the two-writer rendezvous and the per-browser evidence. They directly support the comparison.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. **Applied.** Replace W5's action and check cells with:
   - **Action:** “Seed and activate build 1 with 50,000 rows. Import and activate build 2 in one transaction. Import build 3 and throw halfway. Start a read of the active build and its rows before, halfway through and after each replacement.”
   - **Check:** “Before replacing build 1, the reader sees complete build 1. During replacement it sees complete build 1 or 2. After commit it sees complete build 2. Before, during and after the failed build 3 import it sees complete build 2. Inactive builds may stay.”

   **Evidence:** `design.md`, D2, W5 row. Both cells contain the requested wording. The initial seed precedes the replacement reads, and the check requires complete build 2 immediately after commit and throughout the failed build 3 import.

2. **Applied.** Append to W9: “A confirmed storage refusal on open or write in the blocked profile also establishes that saving was unavailable. It is an expected observation, not a failed step. H7 still requires detection before relying on the write and a successful persistent control run.”

   **Evidence:** `design.md:114`, D2, W9 paragraph. All three sentences appear verbatim at the end of the paragraph. The exception covers confirmed storage refusals while preserving both H7 requirements.

3. **Applied.** In carried constraint C1, explicitly include removal of both entries from the root `pubspec.yaml` when `sync-protocol` deletes the packages. Otherwise the workspace retains two missing members.

   **Evidence:** `design.md`, Carried constraints, C1 now begins: “`sync-protocol` deletes both spike packages, both of their entries in the root `pubspec.yaml`, their mise tasks, `store-spike.yml` and their entries in the server Dockerfile, its ignore file and the workspace test, and regenerates the lockfile and notices.”

CHANGES_APPLIED: yes

## Rebuttals

None. The revised design accepts the round 1 findings. All three round 2 Required Changes have been applied and re-checked.
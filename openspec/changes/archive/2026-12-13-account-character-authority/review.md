# Review

## Metadata

- **Round:** 3 (reviewer-only recheck of the Required Changes to `tasks.md`; not a new full round)
- **Prior round:** Round 3 task review, `APPROVE_WITH_CHANGES`, `CHANGES_APPLIED: no`, with three Moderate findings and six required edits. Before that, Round 2 was `APPROVE_WITH_CHANGES`, `CHANGES_APPLIED: yes`, and the owner approved the design on 2026-12-13.
- **Reviewer:** fresh-context Claude (Opus 5.5), read-only tools
- **Reviewed:**
  - **In full:** `tasks.md`, `specs/esi-sso/spec.md` and `scope_policy.dart`.
  - **In part:**
    - `design.md`: consent, C7, C9 and `character-allow` passages, by search.
    - `specs/member-accounts/spec.md`: the row 104 scenario.
    - `server_sso_grants.dart:75-244`.
    - `connected_sso_test.dart`: the bodies behind rows 29, 33 and 35–37, and other opt-in call sites.
    - `write_outcome_test.dart`: test names only.
  - **Not reopened:** `proposal.md`, the `esi-call-log` and `web-session` deltas, ADRs, skills and settled design decisions. None of the six edits depends on them.

### Recheck of the six required edits

| # | Edit | Result | Evidence in `tasks.md` |
|---|---|---|---|
| 1 | M1, task 5.1 | Satisfied | 5.1 starts by changing both named tests. It expects row 76's refusal, no opt-in row, and an unchanged assignment, proof and revision. A required rule or explicit `character-allow` must prove that the assignment itself blocks approval. |
| 2 | M2, rows 36 and 37 | Satisfied | Both rows are `green` and name the correct file and existing tests (`connected_sso_test.dart:2464,2473`). |
| 3 | M2, tasks 2.1 and 2.2 | Satisfied | 2.1 now lists row 38 alone and covers rows 36–37 through the target routes as extra tests. 2.2 reruns rows 36–37. |
| 4 | M3, row 104 | Satisfied | 1.3 verifies only the retained permission, opt-in, session and receipt parts. 4.1 adds the failing cases. 4.2 finishes the receiving account's read and removal and the pending approval, then marks the row green. |
| 5 | M3, row 38 | Satisfied | 2.2 covers details and removal only and keeps the row red. Approval is in 3.1 and 3.2, reading in 4.1 and 4.2, and movement in 5.1 and 5.2. Only 5.2 marks it green, once all three actions refuse without disclosure, EVE contact or changes. |
| 6 | M3, row 63 | Satisfied | 2.2 covers clearing and no-read only. 3.1 and 3.2 cover the earlier pending approval. The app half stays in 9.1 and 9.2. |

### Behaviour checks

- **Consent during a device assignment:** the required-rule route is sound. A required rule supplies the scopes without an opt-in row (`server_sso_grants.dart:93-96`, `scope_policy.dart:128-129`), so missing consent cannot explain the refusal.
- **Blocked targets:** 2.2 denies missing and foreign characters but still allows authorized removal for a linked blocked target. That matches both row 38, which covers approval, reading and movement, and row 53, which permits removal.
- **Row references:** the row numbers used in the six edits still point to the intended scenarios.

## Findings

### Critical (blocking)

None.

### Moderate

None open. The three prior findings are resolved:

- **M1 (resolved).** Three green rows relied on tests that asserted the behaviour C9 forbids. Edit 1 updates those tests before the C9 refusal is implemented and keeps proof that the assignment blocks approval.
- **M2 (resolved).** Rows 36 and 37 were marked red although the behaviour already works. Edits 2 and 3 mark them green with a rerun.
- **M3 (resolved).** Rows 38, 63 and 104 were assigned to tasks that run before the code they need. Edits 4–6 split the partial checks. For rows 38 and 104 they also name the task that turns the row green.

### Suggestions

No new suggestions. Both prior ones were also taken up:

- **S1.** 6.2 now builds the target-bound `character-move` client, and 6.1 and 6.2 cover the move part of row 65.
- **S2.** 7.2 now migrates the signer-only permission presses in `write_outcome_test.dart` and keeps the account reload assertions.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

All six edits to `tasks.md` are applied and rechecked. Nothing is outstanding.

1. **M1, task 5.1:** update the two existing tests behind rows 29, 33 and 35 to expect row 76's refusal, with separate proof that the assignment blocks approval. **Confirmed.**
2. **M2, test map rows 36 and 37:** mark green with the existing file and test names. **Confirmed.**
3. **M2, tasks 2.1 and 2.2:** limit the red work to row 38, rerun rows 36–37 and add target-route cases as extra tests. **Confirmed.**
4. **M3, row 104:** verify the retained parts in 1.3, then finish the row and mark it green in 4.2. **Confirmed.**
5. **M3, row 38:** stage it across approval, reading and movement, and keep it red until 5.2. **Confirmed.**
6. **M3, row 63:** verify clearing and no-read in 2.2, and the earlier pending approval in 3.1 and 3.2. **Confirmed.**

CHANGES_APPLIED: yes

## Rebuttals

None. All three Moderate findings were fixed in `tasks.md`, as cited in the recheck table, and none was rebutted.